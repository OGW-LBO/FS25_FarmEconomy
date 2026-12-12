-- The job market for helpers: what they cost, what they ask for and whether one is free.

HelperMarket = {}

HelperMarket.MODE_FIXED_PRICE = 1
HelperMarket.DIFFICULTY_AUTO = 0
HelperMarket.DIFFICULTY_CUSTOM = 4

--- Settings and texts of the wage levels, by the value of the setting.
local WAGE_LEVELS = {
    [0] = { setting = "factorApprentice", text = "hl_stufeAzubi" },
    [1] = { setting = "factorUnskilled", text = "hl_stufeQuer" },
    [2] = { setting = "factorSkilled", text = "hl_stufeAusgelernt" },
    [3] = { setting = "factorCustom", text = "hl_stufeEigen" },
}

--- Prices at normal difficulty.
HelperMarket.BASE_PRICES = {
    fixedWage = 500,
    fixedMarketBase = 400,
    priceLight = 200,
    priceMedium = 350,
    priceGround = 450,
    priceBale = 350,
    priceHarvest = 650,
    priceChop = 750,
}

local DIFFICULTY_FACTORS = { 0.6, 1, 1.6 }
local NORMAL_DIFFICULTY = 2
local PRICE_STEP = 10

local isLogging = false

--- Kinds of work, the first one that fits a machine of the team counts.
local TASKS = {
    { price = "priceChop", text = "hl_taskHaeckseln", specs = { "spec_forageWagon", "spec_woodHarvester" } },
    { price = "priceHarvest", text = "hl_taskDreschen", specs = { "spec_combine" } },
    { price = "priceGround", text = "hl_taskBoden", specs = { "spec_plow", "spec_cultivator", "spec_mulcher", "spec_stonePicker" } },
    { price = "priceBale", text = "hl_taskPressen", specs = { "spec_baler", "spec_baleWrapper" } },
    { price = "priceMedium", text = "hl_taskMittel", specs = { "spec_sowingMachine", "spec_sprayer", "spec_roller" } },
    { price = "priceLight", text = "hl_taskLeicht", specs = { "spec_mower", "spec_windrower", "spec_tedder" } },
}
local DEFAULT_TASK = { price = "fixedMarketBase", text = "hl_taskStandard" }

function HelperMarket.isFixedPrice()
    return EconomySettings.helper.paymentMode == HelperMarket.MODE_FIXED_PRICE
end

--- Returns the factor on the hourly wage of the game.
function HelperMarket.getWageFactor()
    local settings = EconomySettings.helper
    return settings[WAGE_LEVELS[settings.wageLevel].setting]
end

function HelperMarket.getWageLevelKey()
    return WAGE_LEVELS[EconomySettings.helper.wageLevel].text
end

local function getDifficulty()
    local level = EconomySettings.helper.difficultyLevel
    if level == HelperMarket.DIFFICULTY_AUTO then
        return g_currentMission.missionInfo.economicDifficulty or NORMAL_DIFFICULTY
    end
    return level
end

--- Returns a price of the list above. Only the custom difficulty uses the prices of the player.
function HelperMarket.getPrice(key)
    if EconomySettings.helper.difficultyLevel == HelperMarket.DIFFICULTY_CUSTOM then
        return EconomySettings.helper[key]
    end
    local factor = DIFFICULTY_FACTORS[getDifficulty()] or 1
    return Formatter.round(HelperMarket.BASE_PRICES[key] * factor, PRICE_STEP)
end

local function hasSpecialization(vehicles, names)
    for _, vehicle in ipairs(vehicles) do
        for _, name in ipairs(names) do
            if vehicle[name] ~= nil then
                return true
            end
        end
    end
    return false
end

--- Returns the kind of work a vehicle and its implements are made for.
function HelperMarket.getTask(vehicle)
    if vehicle ~= nil then
        local vehicles = vehicle.rootVehicle:getChildVehicles()
        for _, task in ipairs(TASKS) do
            if hasSpecialization(vehicles, task.specs) then
                return task
            end
        end
    end
    return DEFAULT_TASK
end

--- Looks for a helper. Returns whether one is free, the kind of work and the price asked for.
function HelperMarket.findHelper(vehicle)
    local settings = EconomySettings.helper
    local task = HelperMarket.getTask(vehicle)
    local spread = math.max(0, settings.marketMax - settings.marketMin)
    local demand = settings.marketMin + math.random() * spread
    local offer = HelperMarket.getWageFactor()
    if HelperMarket.isFixedPrice() then
        demand = HelperMarket.getPrice(task.price) * demand
        offer = HelperMarket.getPrice("fixedWage")
    end
    local isFound = not settings.randomAvailability or offer >= demand
    if isLogging then
        Logging.info("[FarmEconomy] Helper for %s: offer %.2f, asked %.2f, found %s", task.text, offer, demand, tostring(isFound))
    end
    return isFound, task, demand
end

local function getStatus()
    local settings = EconomySettings.helper
    local lines = { string.format("Helpers: enabled=%s, %s, %s x%.2f, fixed price %s, random=%s (%.2f to %.2f), free supplies=%s",
        tostring(settings.isActive), HelperMarket.isFixedPrice() and "fixed price" or "hourly wage",
        Formatter.text(HelperMarket.getWageLevelKey()), HelperMarket.getWageFactor(), Formatter.money(HelperMarket.getPrice("fixedWage")),
        tostring(settings.randomAvailability), settings.marketMin, settings.marketMax, tostring(settings.freeSupplies)) }
    for _, task in ipairs(TASKS) do
        table.insert(lines, string.format("  %s: %s", Formatter.text(task.text), Formatter.money(HelperMarket.getPrice(task.price))))
    end
    return table.concat(lines, "\n")
end

local function testMarket()
    local vehicle = g_localPlayer ~= nil and g_localPlayer:getCurrentVehicle() or nil
    local numFound = 0
    for _ = 1, 100 do
        if HelperMarket.findHelper(vehicle) then
            numFound = numFound + 1
        end
    end
    return string.format("A helper was free in %d of 100 tries.", numFound)
end

local function toggleLog()
    isLogging = not isLogging
    return "Log of the helper market: " .. (isLogging and "on" or "off")
end

function HelperMarket.start()
    ConsoleCommands.add("hlDebug", "Switches the log of the helper market on or off", toggleLog)
    ConsoleCommands.add("hlStatus", "Shows wages and prices of the helpers", getStatus)
    ConsoleCommands.add("hlTest", "Tries a hundred times to find a helper", testMarket)
end
