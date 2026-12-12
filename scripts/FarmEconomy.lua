-- Starts and stops all modules of the mod and passes on new days, new months and saving.

FarmEconomy = {}

--- True from loading the map until leaving the savegame.
FarmEconomy.isRunning = false

local FILENAME = "FS25_FarmEconomy.xml"
local ROOT = "agrarOekonomie"
local STATE = ROOT .. ".grundsteuer"

local isMissionStarted = false
local savedPeriod = nil

--- Modules with a function start, in this order.
local MODULES = {
    EconomySettings, MoneyTypeFilter, PriceAutomation, FleetTaxBilling, HelperMarket, HelperBilling,
    AnnualReport, CashBook, ChargesOverview, MachineReport, FleetExport, RepairEconomics,
    FuelUsage, BaleMaterialUsage, ProductionSpeed,
}

--- Modules with a function save.
local STORES = {
    SettingsStorage, MoneyTypeFilter, PriceAutomation, FleetTaxBilling, AnnualReport, CashBookStorage, ProductionSpeed,
}

--- Modules with a function reset.
local RESETS = {
    SafetyBrake, SavingsInterest, PriceAutomation, MoneyTypeFilter, AnnualReport, CashBook, ChargesOverview, MachineAccounts,
    MachineReport, FleetExport, FuelUsage, ProductionSpeed, RepairWorkshop, BookingContext, PublicInterface,
}

local function loadState()
    savedPeriod = nil
    local xmlFile = SavegameStore.open(FILENAME)
    if xmlFile == nil then
        return
    end
    if xmlFile:getBool(STATE .. "#initialisiert", false) then
        savedPeriod = xmlFile:getInt(STATE .. "#lastPeriod", 0)
    end
    SafetyBrake.load(xmlFile, ROOT)
    xmlFile:delete()
end

local function saveState()
    SavegameStore.write(FILENAME, ROOT, function(xmlFile)
        xmlFile:setBool(STATE .. "#initialisiert", true)
        xmlFile:setInt(STATE .. "#lastDay", GameClock.getDay())
        xmlFile:setInt(STATE .. "#lastPeriod", GameClock.lastPeriod or GameClock.getPeriod())
        SafetyBrake.save(xmlFile, ROOT)
    end)
end

local function getStatus()
    local settings = EconomySettings.economy
    local lines = { string.format("Farm Economy: prices=%s, crops x%.2f, products x%.2f, property tax=%s (%.1f %% per year)",
        tostring(settings.pricesEnabled), settings.priceCrops, settings.priceProducts,
        tostring(settings.propertyTaxEnabled), settings.propertyTaxPerYear * 100) }
    table.insert(lines, PriceAutomation.getStatusLine())
    for _, line in ipairs(SafetyBrake.getStatusLines()) do
        table.insert(lines, line)
    end
    return table.concat(lines, "\n")
end

local function startDisplay()
    FarmTablet.load()
    HelperDialog.load()
    EconomyMenuPage.start()
    ConsoleCommands.add("hlMenu", "Opens the panel for the wages of the helpers", function()
        HelperDialog.open()
        return "Panel for the helpers opened."
    end)
end

function FarmEconomy:loadMap(filename)
    FarmEconomy.isRunning = true
    isMissionStarted = false
    MoneyTypes.register()
    if FarmAccess.isServer() then
        loadState()
    end
    for _, module in ipairs(MODULES) do
        module.start()
    end
    ConsoleCommands.add("aoStatus", "Shows the state of Farm Economy", getStatus)
    if FarmAccess.isServer() then
        g_messageCenter:subscribe(MessageType.FARM_DELETED, FarmEconomy.onFarmDeleted, FarmEconomy)
    end
    if FarmAccess.hasDisplay() then
        startDisplay()
    end
end

--- Takes the taxes of a new month together, so the safety brake sees all of them.
local function onNewMonth(period, lastPeriod)
    FleetTaxBilling.onPeriodChanged(period)
    PropertyTax.onPeriodChanged()
    SavingsInterest.onPeriodChanged()
    SafetyBrake.settle()
    AnnualReport.onPeriodChanged(period, lastPeriod)
    PriceAutomation.onPeriodChanged()
end

--- The calendar, the vehicles and the buildings of the savegame are there in the first frame.
local function onMissionStarted()
    isMissionStarted = true
    GameClock.start(savedPeriod)
    ProductionSpeed.onMissionStarted()
    AnnualReport.onMissionStarted()
end

local function updateServer(dt)
    if not isMissionStarted then
        onMissionStarted()
    end
    local lastPeriod = GameClock.lastPeriod
    local isNewDay, isNewPeriod = GameClock.poll()
    if isNewDay then
        SafetyBrake.onDayChanged()
        CashBook.onDayChanged()
    end
    if isNewPeriod then
        onNewMonth(GameClock.getPeriod(), lastPeriod)
    end
    MachineAccounts.update(dt)
    FleetExport.update(dt)
    FrameQueue.update()
end

function FarmEconomy:update(dt)
    if not FarmEconomy.isRunning then
        return
    end
    BookingContext.reset()
    if FarmAccess.isServer() then
        updateServer(dt)
    end
end

function FarmEconomy:draw()
    if FarmEconomy.isRunning and FarmAccess.hasDisplay() then
        FuelDisplay.draw()
    end
end

--- Called by the game after it has written its own files of the savegame.
function FarmEconomy.onSave()
    if not FarmEconomy.isRunning or not FarmAccess.isServer() then
        return
    end
    saveState()
    for _, store in ipairs(STORES) do
        store.save()
    end
    FleetExport.onSave()
end

function FarmEconomy:onFarmDeleted(farmId)
    SafetyBrake.onFarmDeleted(farmId)
    AnnualReport.onFarmDeleted(farmId)
    CashBook.onFarmDeleted(farmId)
end

function FarmEconomy:deleteMap()
    if not FarmEconomy.isRunning then
        return
    end
    FrameQueue.flush()
    FarmEconomy.isRunning = false
    g_messageCenter:unsubscribeAll(FarmEconomy)
    ConsoleCommands.removeAll()
    EconomyMenuPage.stop()
    HelperBilling.stop()
    EconomySettings.stop()
    GameClock.stop()
    for _, module in ipairs(RESETS) do
        module.reset()
    end
end

addModEventListener(FarmEconomy)
