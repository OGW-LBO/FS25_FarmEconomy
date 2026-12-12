-- Makes repairs more expensive the more a machine was used and tells when a new one pays off.

RepairEconomics = {}

RepairEconomics.LEVEL_OK = 0
RepairEconomics.LEVEL_EXPENSIVE = 1
RepairEconomics.LEVEL_UNECONOMIC = 2

--- Settings of the machine classes for wear and for the limits of a replacement.
local CLASSES = {
    harvester = { wear = "classWearHarvester", replacement = "classReplacementHarvester" },
    motor = { wear = "classWearMotor", replacement = "classReplacementMotor" },
    tool = { wear = "classWearTool", replacement = "classReplacementTool" },
}

local function getClass(vehicle)
    if vehicle.spec_combine ~= nil then
        return CLASSES.harvester
    elseif vehicle.spec_motorized == nil and vehicle.spec_attachable ~= nil then
        return CLASSES.tool
    end
    return CLASSES.motor
end

local function getClassFactor(vehicle, kind)
    local settings = EconomySettings.repair
    return settings.classesEnabled and settings[getClass(vehicle)[kind]] or 1
end

function RepairEconomics.getHours(vehicle)
    return vehicle.operatingTime / 3600000
end

--- Returns the value by age and use without the costs of open repairs, or nil.
function RepairEconomics.getResaleValue(vehicle)
    local storeItem = g_storeManager:getItemByXMLFilename(vehicle.configFileName)
    if storeItem == nil then
        return nil
    end
    local value = Vehicle.calculateSellPrice(storeItem, vehicle.age, vehicle.operatingTime, vehicle:getPrice(), 0, 0)
    return value > 0 and value or nil
end

--- Returns the factor on the price of a repair by use, former repairs and age.
function RepairEconomics.getFactor(vehicle)
    local settings = EconomySettings.repair
    local factor = 1 + settings.factorHours * math.min(RepairEconomics.getHours(vehicle) / settings.referenceHours, 1)
    factor = factor + settings.factorPerRepair * vehicle.repairHistory.numRepairs
    if (vehicle.lifetime or 0) > 0 then
        factor = factor + settings.factorAge * math.min(vehicle.age / vehicle.lifetime, 1)
    end
    return math.min(factor, settings.factorMax)
end

local function getLevel(value, warning, critical)
    if critical > 0 and value >= critical then
        return RepairEconomics.LEVEL_UNECONOMIC
    elseif warning > 0 and value >= warning then
        return RepairEconomics.LEVEL_EXPENSIVE
    end
    return RepairEconomics.LEVEL_OK
end

--- Returns the share of all repairs in the value of the machine and the level of the warning.
-- Cheap machines give no warning before the repairs reach a part of their new price.
function RepairEconomics.getRating(vehicle)
    local settings = EconomySettings.repair
    local price = vehicle:getPrice()
    local value = settings.rateByResaleValue and RepairEconomics.getResaleValue(vehicle) or price
    if value <= 0 then
        return 0, RepairEconomics.LEVEL_OK
    end
    local costs = vehicle.repairHistory.totalCosts
    local share = costs / value
    if costs < settings.replacementMinNewPrice * price then
        return share, RepairEconomics.LEVEL_OK
    end
    local factor = getClassFactor(vehicle, "replacement")
    local costLevel = getLevel(share, settings.warnShare * factor, settings.criticalShare * factor)
    local hourLevel = getLevel(RepairEconomics.getHours(vehicle), settings.warnHours * factor, settings.criticalHours * factor)
    return share, math.max(costLevel, hourLevel)
end

function RepairEconomics.getRepairPriceFactor(vehicle)
    return EconomySettings.repair.baseFactorRepair * RepairEconomics.getFactor(vehicle)
end

--- Returns the factor on the damage a machine takes while working.
function RepairEconomics.getDamageFactor(vehicle)
    return EconomySettings.repair.damageSpeed * getClassFactor(vehicle, "wear")
end

local function describeCurrent()
    local vehicle = g_localPlayer ~= nil and g_localPlayer:getCurrentVehicle() or nil
    if vehicle == nil or vehicle.repairHistory == nil then
        return "Enter a vehicle first."
    end
    local settings = EconomySettings.repair
    local share, level = RepairEconomics.getRating(vehicle)
    local factor = getClassFactor(vehicle, "replacement")
    return table.concat({
        string.format("%s: new price %s, resale value %s", vehicle:getFullName(), Formatter.money(vehicle:getPrice()),
            Formatter.money(RepairEconomics.getResaleValue(vehicle) or 0)),
        string.format("  %.1f h, damage %.1f %%, %d repairs for %s", RepairEconomics.getHours(vehicle),
            vehicle:getDamageAmount() * 100, vehicle.repairHistory.numRepairs, Formatter.money(vehicle.repairHistory.totalCosts)),
        string.format("  repair factor x%.2f x%.2f (at most x%.2f), repair now %s", settings.baseFactorRepair,
            RepairEconomics.getFactor(vehicle), settings.factorMax, Formatter.money(vehicle:getRepairPrice())),
        string.format("  share %.1f %% of the value (warning %.0f %%, critical %.0f %%), level %d", share * 100,
            settings.warnShare * factor * 100, settings.criticalShare * factor * 100, level),
    }, "\n")
end

function RepairEconomics.start()
    ConsoleCommands.add("roStatus", "Shows the repair costs of the current vehicle", describeCurrent)
end
