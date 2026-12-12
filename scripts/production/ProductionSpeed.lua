-- Speeds up or slows down the productions, with one factor for all or one per building.

ProductionSpeed = {}

local FILENAME = "FS25_FarmEconomy_produktion.xml"
local ROOT = "farmEconomyProduktion"

--- The choices of the settings page, 0 means the factor for all productions.
ProductionSpeed.CHOICES = { 0, 0.25, 0.5, 0.75, 1, 1.5, 2, 3, 4, 5, 8, 10 }

local COSTS_SAME = 0
local COSTS_ROOT = 1

local CYCLE_FIELDS = { "cyclesPerMonth", "cyclesPerHour", "cyclesPerMinute" }
local COST_FIELDS = { "costsPerActiveMonth", "costsPerActiveHour", "costsPerActiveMinute" }

--- Factors by placeable, the ids of the savegame are only known to the server.
local factors = {}
--- Factors from the savegame by unique id, until the buildings are loaded.
local savedFactors = {}

local function getPlaceable(productionPoint)
    return productionPoint.owningPlaceable
end

function ProductionSpeed.getName(productionPoint)
    return productionPoint:getName() or getPlaceable(productionPoint):getName()
end

--- Returns the factor of a single building, 0 means it follows the factor for all.
function ProductionSpeed.getSingle(productionPoint)
    return factors[getPlaceable(productionPoint)] or 0
end

function ProductionSpeed.getFactor(productionPoint)
    if not EconomySettings.economy.productionEnabled then
        return 1
    end
    local single = ProductionSpeed.getSingle(productionPoint)
    return single > 0 and single or EconomySettings.economy.productionFactor
end

--- Returns the factor on the running costs that goes with a speed.
function ProductionSpeed.getCostFactor(factor)
    local mode = EconomySettings.economy.productionCostMode
    if mode == COSTS_SAME then
        return 1
    elseif mode == COSTS_ROOT then
        return math.sqrt(factor)
    end
    return factor
end

local function scale(production, fields, factor)
    local originals = production.speedOriginals
    for _, field in ipairs(fields) do
        if production[field] ~= nil then
            originals[field] = originals[field] or production[field]
            production[field] = originals[field] * factor
        end
    end
end

function ProductionSpeed.applyTo(productionPoint)
    if getPlaceable(productionPoint) == nil then
        return
    end
    local factor = ProductionSpeed.getFactor(productionPoint)
    for _, production in ipairs(productionPoint.productions) do
        production.speedOriginals = production.speedOriginals or {}
        scale(production, CYCLE_FIELDS, factor)
        scale(production, COST_FIELDS, ProductionSpeed.getCostFactor(factor))
    end
end

function ProductionSpeed.applyToAll()
    for _, productionPoint in ipairs(g_currentMission.productionChainManager.productionPoints) do
        ProductionSpeed.applyTo(productionPoint)
    end
end

--- Returns the productions of a farm sorted by name.
function ProductionSpeed.getProductionPoints(farmId)
    local points = {}
    for _, productionPoint in ipairs(g_currentMission.productionChainManager:getProductionPointsForFarmId(farmId) or {}) do
        if getPlaceable(productionPoint) ~= nil then
            table.insert(points, productionPoint)
        end
    end
    table.sort(points, function(a, b) return ProductionSpeed.getName(a) < ProductionSpeed.getName(b) end)
    return points
end

--- Returns the factors as a list of { placeable, factor }.
function ProductionSpeed.getList()
    local list = {}
    for placeable, factor in pairs(factors) do
        table.insert(list, { placeable = placeable, factor = factor })
    end
    return list
end

--- Takes the factors of the server.
function ProductionSpeed.setList(list)
    factors = {}
    for _, entry in ipairs(list) do
        if entry.placeable ~= nil then
            factors[entry.placeable] = entry.factor
        end
    end
    ProductionSpeed.applyToAll()
end

function ProductionSpeed.sendState(connection)
    connection:sendEvent(ProductionSpeedEvent.newState(ProductionSpeed.getList()))
end

--- Changes the factor of one building on the server and tells everybody.
function ProductionSpeed.change(placeable, factor)
    local max = ProductionSpeed.CHOICES[#ProductionSpeed.CHOICES]
    factor = math.min(math.max(factor, 0), max)
    factors[placeable] = factor > 0 and factor or nil
    ProductionSpeed.applyToAll()
    g_server:broadcastEvent(ProductionSpeedEvent.newState(ProductionSpeed.getList()), false)
end

--- Changes the factor of one building from the settings page.
function ProductionSpeed.setSingle(productionPoint, factor)
    local placeable = getPlaceable(productionPoint)
    if FarmAccess.isServer() then
        ProductionSpeed.change(placeable, factor)
    elseif FarmAccess.isLocalAdmin() then
        g_client:getServerConnection():sendEvent(ProductionSpeedEvent.newChange(placeable, factor))
    end
end

function ProductionSpeed.save()
    SavegameStore.write(FILENAME, ROOT, function(xmlFile)
        local i = 0
        for placeable, factor in pairs(factors) do
            local key = string.format("%s.produktion(%d)", ROOT, i)
            xmlFile:setString(key .. "#uniqueId", placeable:getUniqueId())
            xmlFile:setFloat(key .. "#faktor", factor)
            i = i + 1
        end
    end)
end

local function loadState()
    local xmlFile = SavegameStore.open(FILENAME)
    if xmlFile == nil then
        return
    end
    xmlFile:iterate(ROOT .. ".produktion", function(_, key)
        local uniqueId = xmlFile:getString(key .. "#uniqueId")
        local factor = xmlFile:getFloat(key .. "#faktor", 0)
        if uniqueId ~= nil and factor > 0 then
            savedFactors[uniqueId] = factor
        end
    end)
    xmlFile:delete()
end

--- Hands the saved factors to the buildings once the savegame is loaded.
function ProductionSpeed.onMissionStarted()
    for _, productionPoint in ipairs(g_currentMission.productionChainManager.productionPoints) do
        local placeable = getPlaceable(productionPoint)
        local factor = placeable ~= nil and savedFactors[placeable:getUniqueId()] or nil
        if factor ~= nil then
            factors[placeable] = factor
        end
    end
    savedFactors = {}
    ProductionSpeed.applyToAll()
end

local function addProductionPoint(manager, superFunc, productionPoint)
    local isAdded = superFunc(manager, productionPoint)
    if isAdded and FarmEconomy.isRunning then
        ProductionSpeed.applyTo(productionPoint)
    end
    return isAdded
end

local function onPointRemoved(manager, productionPoint)
    local placeable = getPlaceable(productionPoint)
    if placeable ~= nil then
        factors[placeable] = nil
    end
end

local function listAll()
    local lines = {}
    for _, productionPoint in ipairs(g_currentMission.productionChainManager.productionPoints) do
        if getPlaceable(productionPoint) ~= nil then
            table.insert(lines, string.format("%s: x%.2f", ProductionSpeed.getName(productionPoint), ProductionSpeed.getFactor(productionPoint)))
            for _, production in ipairs(productionPoint.productions) do
                table.insert(lines, string.format("  %s: %.3f cycles and %.2f costs per month", tostring(production.id),
                    production.cyclesPerMonth or 0, production.costsPerActiveMonth or 0))
            end
        end
    end
    return table.concat(lines, "\n")
end

function ProductionSpeed.start()
    if FarmAccess.isServer() then
        loadState()
    end
    EconomySettings.addListener(ProductionSpeed.applyToAll)
    ConsoleCommands.add("aoProdDump", "Lists the speed and the costs of the productions", listAll)
end

function ProductionSpeed.reset()
    factors, savedFactors = {}, {}
end

ProductionChainManager.addProductionPoint = Utils.overwrittenFunction(ProductionChainManager.addProductionPoint, addProductionPoint)
ProductionChainManager.removeProductionPoint = Utils.prependedFunction(ProductionChainManager.removeProductionPoint, onPointRemoved)
