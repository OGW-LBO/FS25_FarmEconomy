-- Compares the income per hectare with the chosen difficulty once a year and moves the
-- selling price factors step by step.

PriceAutomation = {}

local FILENAME = "FS25_FarmEconomy_Automatik.xml"
local ROOT = "farmEconomyAutomatik"
local MIN_HECTARES = 2
local FACTOR_MIN = 0.5
local FACTOR_MAX = 1
local COARSE_GRID = 0.05
local FINE_GRID = 0.01

--- Target income per hectare of the levels.
local LEVELS = {
    [0] = { 2600, 3600 },
    [1] = { 2000, 2700 },
    [2] = { 1600, 2100 },
    [3] = { 1300, 1800 },
}
local LEVEL_CUSTOM = 4

PriceAutomation.isStarted = false
PriceAutomation.numPeriods = 0
PriceAutomation.rawRevenue = 0
--- Income per hectare and factor of the last result, -1 before the first one.
PriceAutomation.lastResult = -1
PriceAutomation.lastFactor = -1

local function clamp(value, min, max)
    return math.min(math.max(value, min), max)
end

function PriceAutomation.getTarget()
    local settings = EconomySettings.economy
    local min, max = settings.autoTargetMin, settings.autoTargetMax
    if settings.autoLevel ~= LEVEL_CUSTOM then
        min, max = unpack(LEVELS[settings.autoLevel])
    end
    return math.min(min, max), math.max(min, max)
end

--- Returns the field area of all farms, or their land when they own no field.
function PriceAutomation.getHectares()
    local sum = 0
    for _, field in pairs(g_fieldManager:getFields()) do
        if field.farmland ~= nil and FarmAccess.isPlayerFarm(g_farmlandManager:getFarmlandOwner(field.farmland.id)) then
            sum = sum + (field.areaHa or 0)
        end
    end
    if sum == 0 then
        for _, farmId in ipairs(FarmAccess.getPlayerFarmIds()) do
            local _, _, hectares = PropertyTax.getLand(farmId)
            sum = sum + hectares
        end
    end
    return sum
end

--- Counts the income before the factor is applied.
function PriceAutomation.addRevenue(moneyType, amount)
    if PriceAutomation.isStarted and SellingPrices.isAffected(moneyType) then
        PriceAutomation.rawRevenue = PriceAutomation.rawRevenue + amount
    end
end

--- Returns the factor for the next year and the key of the message.
local function getNextFactor(factor, rawPerHa, targetMin, targetMax)
    local settings = EconomySettings.economy
    local result = rawPerHa * factor
    if not settings.pricesEnabled or (result >= targetMin and result <= targetMax) then
        return factor, "ao_msg_autoPasst"
    end

    local step = settings.autoStep
    local grid = step >= COARSE_GRID and COARSE_GRID or FINE_GRID
    local ideal = (targetMin + targetMax) / 2 / rawPerHa
    local goal = clamp(clamp(ideal, factor - step, factor + step), FACTOR_MIN, FACTOR_MAX)
    goal = clamp(Formatter.round(goal, grid), FACTOR_MIN, FACTOR_MAX)
    if math.abs(goal - factor) >= 0.001 then
        return goal, "ao_msg_autoAnpassung"
    elseif factor <= FACTOR_MIN + 0.001 or factor >= FACTOR_MAX - 0.001 then
        return factor, "ao_msg_autoGrenze"
    end
    return factor, "ao_msg_autoPasst"
end

--- A factor the player has set beyond the limits only moves back towards them.
local function shiftProducts(value, delta)
    return clamp(value + delta, math.min(FACTOR_MIN, value), math.max(FACTOR_MAX, value))
end

local function adjustFactors(rawPerHa, targetMin, targetMax)
    local settings = EconomySettings.economy
    local oldFactor = settings.priceCrops
    local factor, key = getNextFactor(oldFactor, rawPerHa, targetMin, targetMax)
    local values = { { Notifier.MONEY, PriceAutomation.lastResult }, { Notifier.MONEY, targetMin }, { Notifier.MONEY, targetMax },
        { Notifier.FACTOR, oldFactor } }
    if factor ~= oldFactor then
        table.insert(values, { Notifier.FACTOR, factor })
        EconomySettings.change({
            { "economy", "priceCrops", factor },
            { "economy", "priceProducts", shiftProducts(settings.priceProducts, factor - oldFactor) },
        })
    end
    Notifier.send(nil, key, values)
end

--- Computes the result of the measured months and adjusts the factors.
function PriceAutomation.evaluate()
    local settings = EconomySettings.economy
    local hectares = PriceAutomation.getHectares()
    if hectares < MIN_HECTARES or PriceAutomation.rawRevenue <= 0 then
        if settings.autoEnabled then
            Notifier.send(nil, "ao_msg_autoZuWenig")
        end
        return
    end

    local oldFactor = settings.priceCrops
    local rawPerHa = PriceAutomation.rawRevenue / hectares
    local targetMin, targetMax = PriceAutomation.getTarget()
    PriceAutomation.lastResult = rawPerHa * oldFactor
    if settings.autoEnabled then
        adjustFactors(rawPerHa, targetMin, targetMax)
    end
    PriceAutomation.lastFactor = settings.priceCrops
    Logging.info("[FarmEconomy] Price automation: %.0f per ha on %.1f ha, target %.0f to %.0f, factor %.2f -> %.2f.",
        PriceAutomation.lastResult, hectares, targetMin, targetMax, oldFactor, settings.priceCrops)
end

local function restart()
    PriceAutomation.numPeriods, PriceAutomation.rawRevenue = 0, 0
end

--- The first measurement starts with a full month.
function PriceAutomation.onPeriodChanged()
    if not PriceAutomation.isStarted then
        PriceAutomation.isStarted = true
        restart()
        if EconomySettings.economy.autoEnabled then
            Notifier.send(nil, "ao_msg_autoStart")
        end
    else
        PriceAutomation.numPeriods = PriceAutomation.numPeriods + 1
        if PriceAutomation.numPeriods >= GameClock.MONTHS_PER_YEAR then
            PriceAutomation.evaluate()
            restart()
        end
    end
    g_server:broadcastEvent(PriceAutomationEvent.new(), false)
end

--- Returns the title of the section on the settings page.
function PriceAutomation.getHeaderText()
    if PriceAutomation.lastResult >= 0 then
        return Formatter.format("ao_auto_kopfBilanz", Formatter.money(PriceAutomation.lastResult), Formatter.number(PriceAutomation.lastFactor, 2))
    end
    return Formatter.format("ao_auto_kopfLaeuft", PriceAutomation.numPeriods)
end

function PriceAutomation.getStatusLine()
    local targetMin, targetMax = PriceAutomation.getTarget()
    return string.format("  Price automation: %s, target %.0f to %.0f per ha, month %d of 12, revenue %.0f, %.1f ha, last result %.0f",
        tostring(EconomySettings.economy.autoEnabled), targetMin, targetMax, PriceAutomation.numPeriods,
        PriceAutomation.rawRevenue, PriceAutomation.getHectares(), PriceAutomation.lastResult)
end

local function loadState()
    local xmlFile = SavegameStore.open(FILENAME)
    if xmlFile == nil then
        return
    end
    PriceAutomation.isStarted = xmlFile:getBool(ROOT .. "#gestartet", false)
    PriceAutomation.numPeriods = xmlFile:getInt(ROOT .. "#perioden", 0)
    PriceAutomation.rawRevenue = xmlFile:getFloat(ROOT .. "#rohErloes", 0)
    PriceAutomation.lastResult = xmlFile:getFloat(ROOT .. "#letzteBilanz", -1)
    PriceAutomation.lastFactor = xmlFile:getFloat(ROOT .. "#letzterFaktor", -1)
    xmlFile:delete()
end

function PriceAutomation.save()
    SavegameStore.write(FILENAME, ROOT, function(xmlFile)
        xmlFile:setBool(ROOT .. "#gestartet", PriceAutomation.isStarted)
        xmlFile:setInt(ROOT .. "#perioden", PriceAutomation.numPeriods)
        xmlFile:setFloat(ROOT .. "#rohErloes", PriceAutomation.rawRevenue)
        xmlFile:setFloat(ROOT .. "#letzteBilanz", PriceAutomation.lastResult)
        xmlFile:setFloat(ROOT .. "#letzterFaktor", PriceAutomation.lastFactor)
    end)
end

local function evaluateNow()
    if not FarmAccess.isServer() then
        return "Only possible on the server."
    end
    PriceAutomation.isStarted = true
    PriceAutomation.evaluate()
    restart()
    g_server:broadcastEvent(PriceAutomationEvent.new(), false)
    return PriceAutomation.getStatusLine()
end

function PriceAutomation.start()
    if FarmAccess.isServer() then
        loadState()
    end
    ConsoleCommands.add("aoAutoBilanz", "Computes the result of the price automation now", evaluateNow)
end

function PriceAutomation.reset()
    PriceAutomation.isStarted = false
    PriceAutomation.lastResult, PriceAutomation.lastFactor = -1, -1
    restart()
end
