-- Adjusts how much fuel the engines burn: separate factors for field work and road, a fixed
-- amount per kilowatt hour and a load curve closer to a real diesel engine.

FuelUsage = {}

--- Factors of the setting for fuel usage in the game.
local GAME_FACTORS = { 1, 1.5, 2.5 }
local DEFAULT_GAME_FACTOR = 1.5

local WORK_HOLD_MS = 5000
local WORK_AREA_TIMEOUT_MS = 1000
local MAX_LOAD_FACTOR = 1.25
local MIN_GAME_FACTOR = 0.001
local JOULE_PER_KWH = 3600000
local LITERS_PER_MS_TO_HOUR = 3600000

local measurement = nil

local function getGameFactor()
    return GAME_FACTORS[g_currentMission.missionInfo.fuelUsage] or DEFAULT_GAME_FACTOR
end

--- Returns the factor the game uses for the load of the engine.
local function getGameLoadFactor(spec)
    local motor = spec.motor
    local range = motor.maxRpm - motor.minRpm
    if range <= 0 then
        return 0
    end
    local rpmShare = (motor.lastMotorRpm - motor.minRpm) / range
    local rpmFactor = 0.5 + rpmShare * 0.5
    local loadFactor = math.max(spec.smoothedLoadPercentage * rpmShare, 0)
    return 0.5 * (0.2 * rpmFactor + 1.8 * loadFactor)
end

--- Returns the factor of the own load curve. Engines burn more per kilowatt hour below three
--- quarters of their rated speed and above it.
local function getOwnLoadFactor(spec)
    local motor = spec.motor
    local ratedSpeed = motor.peakMotorPowerRotSpeed or 0
    if ratedSpeed <= 0 then
        return nil
    end
    local load = math.min(math.max(spec.smoothedLoadPercentage, 0), 1)
    local speed = motor.lastMotorRpm * math.pi / 30
    local speedShare = speed / ratedSpeed
    local efficiency = 1
    if speed < 0.75 * ratedSpeed then
        efficiency = 1 + 0.00159 * (0.75 * ratedSpeed - speed)
    elseif speed > ratedSpeed then
        efficiency = 1 + 0.004775 * (speed - ratedSpeed)
    end
    local factor = (0.1 * speedShare + 0.9 * load * math.min(speedShare, 1)) * efficiency
    return math.min(math.max(factor, 0), MAX_LOAD_FACTOR)
end

local function isPartWorking(vehicle)
    if vehicle.spec_turnOnVehicle ~= nil and vehicle.spec_turnOnVehicle.isTurnedOn then
        return true
    end
    for _, workArea in ipairs(vehicle.spec_workArea ~= nil and vehicle.spec_workArea.workAreas or {}) do
        local groundNode = workArea.groundReferenceNode
        if workArea.requiresGroundContact and groundNode ~= nil and groundNode.isActive then
            return true
        end
        local time = workArea.lastProcessingTime or 0
        if time > 0 and g_currentMission.time - time < WORK_AREA_TIMEOUT_MS then
            return true
        end
    end
    return false
end

--- Returns whether the team works. Short breaks, for example at the headland, count as work.
function FuelUsage.isWorking(vehicle)
    local rootVehicle = vehicle.rootVehicle
    for _, part in ipairs(rootVehicle:getChildVehicles()) do
        if isPartWorking(part) then
            rootVehicle.lastFuelWorkTime = g_currentMission.time
            return true
        end
    end
    local lastTime = rootVehicle.lastFuelWorkTime
    return lastTime ~= nil and g_currentMission.time - lastTime < WORK_HOLD_MS
end

local function getModeFactor(vehicle)
    local settings = EconomySettings.economy
    return FuelUsage.isWorking(vehicle) and settings.fuelFactor or settings.fuelFactorRoad
end

--- Returns the factor on the consumption of the game. Its own usage setting is taken out.
local function getFactor(vehicle, spec)
    local factor = getModeFactor(vehicle) / getGameFactor()
    if EconomySettings.economy.fuelLoadCurve then
        local gameLoad, ownLoad = getGameLoadFactor(spec), getOwnLoadFactor(spec)
        if ownLoad ~= nil and gameLoad > MIN_GAME_FACTOR then
            factor = factor * ownLoad / gameLoad
        end
    end
    return factor
end

function FuelUsage.getDieselConsumer(vehicle)
    local spec = vehicle.spec_motorized
    for _, consumer in pairs(spec ~= nil and spec.consumers or {}) do
        if consumer.permanentConsumption and consumer.fillType == FillType.DIESEL and consumer.usage > 0 then
            return consumer
        end
    end
    return nil
end

--- Returns the factor that brings the engine to the chosen liters per kilowatt hour.
local function getPowerFactor(vehicle, spec)
    local litersPerKwh = EconomySettings.economy.fuelPerKwh
    local power = spec.motor.peakMotorPower or 0
    local consumer = FuelUsage.getDieselConsumer(vehicle)
    if litersPerKwh <= 0 or power <= 0 or consumer == nil then
        return 1
    end
    return power * litersPerKwh / JOULE_PER_KWH / consumer.usage
end

local function isEngineFuel(fillType)
    return fillType == FillType.DIESEL or fillType == FillType.DEF
end

local function getConsumerFactor(fillType, factor, powerFactor)
    if isEngineFuel(fillType) then
        return factor * powerFactor
    elseif fillType == FillType.ELECTRICCHARGE or fillType == FillType.METHANE then
        return factor
    end
    return 1
end

--- Changes the consumers only while the game computes the consumption.
local function updateConsumers(vehicle, superFunc, dt, accInput)
    if not EconomySettings.economy.fuelEnabled then
        return superFunc(vehicle, dt, accInput)
    end
    local spec = vehicle.spec_motorized
    local factor, powerFactor = getFactor(vehicle, spec), getPowerFactor(vehicle, spec)
    local usages = {}
    for _, consumer in pairs(spec.consumers) do
        if consumer.permanentConsumption then
            usages[consumer] = consumer.usage
            consumer.usage = consumer.usage * getConsumerFactor(consumer.fillType, factor, powerFactor)
        end
    end
    superFunc(vehicle, dt, accInput)
    for consumer, usage in pairs(usages) do
        consumer.usage = usage
    end
end

--- Returns the liters per hour of the game and those with the settings of the mod, or nil for
--- machines without a diesel engine.
function FuelUsage.getLitersPerHour(vehicle, isFullLoad)
    local consumer = FuelUsage.getDieselConsumer(vehicle)
    if consumer == nil then
        return nil, nil
    end
    local spec = vehicle.spec_motorized
    local damageFactor = 1 + vehicle:getVehicleDamage() * Motorized.DAMAGED_USAGE_INCREASE
    local loadFactor = isFullLoad and 1 or getGameLoadFactor(spec)
    local liters = getGameFactor() * damageFactor * loadFactor * consumer.usage * LITERS_PER_MS_TO_HOUR
    if not EconomySettings.economy.fuelEnabled then
        return liters, liters
    end
    local factor = isFullLoad and getModeFactor(vehicle) / getGameFactor() or getFactor(vehicle, spec)
    return liters, liters * factor * getPowerFactor(vehicle, spec)
end

local function describeSettings()
    local settings = EconomySettings.economy
    local lines = { string.format("Fuel usage: enabled=%s, work x%.2f, road x%.2f, %.3f l/kWh, load curve=%s, display=%s",
        tostring(settings.fuelEnabled), settings.fuelFactor, settings.fuelFactorRoad, settings.fuelPerKwh,
        tostring(settings.fuelLoadCurve), tostring(settings.fuelDisplay)) }
    local vehicle = g_localPlayer ~= nil and g_localPlayer:getCurrentVehicle() or nil
    if vehicle ~= nil and FuelUsage.getDieselConsumer(vehicle) ~= nil then
        local gameLiters, liters = FuelUsage.getLitersPerHour(vehicle, true)
        table.insert(lines, string.format("  %s: %s, full load %.1f l/h in the game, %.1f l/h with these settings",
            vehicle:getFullName(), FuelUsage.isWorking(vehicle) and "working" or "driving", gameLiters, liters))
    end
    return table.concat(lines, "\n")
end

--- Called twice: the difference in the tank is the real consumption.
local function measure()
    local vehicle = g_localPlayer ~= nil and g_localPlayer:getCurrentVehicle() or nil
    local consumer = vehicle ~= nil and FuelUsage.getDieselConsumer(vehicle) or nil
    if consumer == nil then
        measurement = nil
        return "Enter a vehicle with a diesel engine first."
    end
    local level = vehicle:getFillUnitFillLevel(consumer.fillUnitIndex) - consumer.fillLevelToChange
    local last = measurement
    if last == nil or last.vehicle ~= vehicle then
        measurement = { vehicle = vehicle, level = level, time = g_time }
        return "Started. Drive for at least a minute and enter the command again."
    end
    measurement = nil
    local seconds = math.max(1, (g_time - last.time) / 1000)
    return string.format("%.2f l in %.0f s = %.1f l/h", last.level - level, seconds, (last.level - level) * 3600 / seconds)
end

function FuelUsage.start()
    ConsoleCommands.add("aoSprit", "Shows the fuel settings and the current vehicle", describeSettings)
    ConsoleCommands.add("aoSpritMessen", "Measures the real consumption, enter it twice", measure)
end

function FuelUsage.reset()
    measurement = nil
end

Motorized.updateConsumers = Utils.overwrittenFunction(Motorized.updateConsumers, updateConsumers)
