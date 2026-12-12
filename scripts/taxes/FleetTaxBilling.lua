-- Writes the bills for the fleet tax, every month or once a year. Runs on the server.

FleetTaxBilling = {}

local FILENAME = "FS25_FleetTax.xml"
local ROOT = "fuhrparkSteuer"
local FIRST_PERIOD = 1

--- Months since the last yearly bill.
FleetTaxBilling.monthsSinceBill = 0

--- Operating times from the savegame by vehicle id, until the vehicles are loaded.
local savedTimes = {}

function FleetTaxBilling.isYearly()
    return EconomySettings.fleet.billingMode == FleetTax.BILLING_YEARLY
end

--- Returns the months until the next bill.
function FleetTaxBilling.getMonthsToBill()
    if not FleetTaxBilling.isYearly() then
        return 1
    end
    local monthsToNewYear = GameClock.MONTHS_PER_YEAR - GameClock.getPeriod() + FIRST_PERIOD
    return math.max(1, math.min(monthsToNewYear, GameClock.MONTHS_PER_YEAR - FleetTaxBilling.monthsSinceBill))
end

--- Returns how many months the next bill will cover.
function FleetTaxBilling.getBilledMonths()
    if not FleetTaxBilling.isYearly() then
        return 1
    end
    return math.min(GameClock.MONTHS_PER_YEAR, FleetTaxBilling.monthsSinceBill + FleetTaxBilling.getMonthsToBill())
end

local function onBooked(farmId, bill, amount, isYearly)
    for _, item in ipairs(bill.items) do
        MachineAccounts.bookCost(item.vehicle, MachineAccounts.FLEET_TAX, amount * item.amount / bill.sum)
    end
    if EconomySettings.fleet.showNotification then
        Notifier.send(farmId, isYearly and "fs_meldungJahr" or "fs_meldungMonat",
            { { Notifier.COUNT, bill.numVehicles }, { Notifier.MONEY, amount } })
    end
    Logging.info("[FarmEconomy] Fleet tax, farm %d: %d machines (%d idle, %d under a roof), charged %.0f.",
        farmId, bill.numVehicles, bill.numIdle, bill.numSheltered, amount)
end

local function charge(numMonths, isYearly)
    for farmId, bill in pairs(FleetTax.calculate(numMonths)) do
        if FarmAccess.isPlayerFarm(farmId) then
            SafetyBrake.addCharge(farmId, bill.sum, MoneyTypes.getFleetTax(), MoneyTypes.SOURCE_FLEET_TAX, function(amount)
                onBooked(farmId, bill, amount, isYearly)
            end)
        end
    end
    for _, vehicle in ipairs(g_currentMission.vehicleSystem.vehicles) do
        FleetTaxInfo.setBilledTime(vehicle, vehicle.operatingTime)
    end
end

--- A yearly bill covers the months that have really passed since the last one.
function FleetTaxBilling.onPeriodChanged(period)
    FleetTaxBilling.monthsSinceBill = math.min(FleetTaxBilling.monthsSinceBill + 1, GameClock.MONTHS_PER_YEAR)
    local isYearly = FleetTaxBilling.isYearly()
    local isDue = not isYearly or period == FIRST_PERIOD or FleetTaxBilling.monthsSinceBill >= GameClock.MONTHS_PER_YEAR
    if not isDue then
        return
    end
    if EconomySettings.fleet.enabled then
        charge(isYearly and FleetTaxBilling.monthsSinceBill or 1, isYearly)
    end
    FleetTaxBilling.monthsSinceBill = 0
end

--- Returns the saved operating time of a vehicle at its last bill, or nil.
function FleetTaxBilling.takeSavedTime(uniqueId)
    local time = savedTimes[uniqueId]
    savedTimes[uniqueId] = nil
    return time
end

local function loadState()
    local xmlFile = SavegameStore.open(FILENAME)
    if xmlFile == nil then
        return
    end
    FleetTaxBilling.monthsSinceBill = xmlFile:getInt(ROOT .. ".state#monateSeitJahr", 0)
    xmlFile:iterate(ROOT .. ".fahrzeuge.fahrzeug", function(_, key)
        local uniqueId = xmlFile:getString(key .. "#id")
        if uniqueId ~= nil then
            savedTimes[uniqueId] = xmlFile:getFloat(key .. "#betriebszeit")
        end
    end)
    xmlFile:delete()
end

function FleetTaxBilling.save()
    SavegameStore.write(FILENAME, ROOT, function(xmlFile)
        xmlFile:setBool(ROOT .. ".state#initialisiert", true)
        xmlFile:setInt(ROOT .. ".state#lastDay", GameClock.getDay())
        xmlFile:setInt(ROOT .. ".state#lastPeriod", GameClock.getPeriod())
        xmlFile:setInt(ROOT .. ".state#monateSeitJahr", FleetTaxBilling.monthsSinceBill)
        local i = 0
        for _, vehicle in ipairs(g_currentMission.vehicleSystem.vehicles) do
            local time = FleetTaxInfo.getBilledTime(vehicle)
            if time ~= nil then
                local key = string.format("%s.fahrzeuge.fahrzeug(%d)", ROOT, i)
                xmlFile:setString(key .. "#id", vehicle:getUniqueId())
                xmlFile:setFloat(key .. "#betriebszeit", time)
                i = i + 1
            end
        end
    end)
end

local function getStatus()
    local settings = EconomySettings.fleet
    local numMonths = FleetTaxBilling.getBilledMonths()
    local lines = { string.format("Fleet tax: enabled=%s, %s, %.1f %% tax and %.1f %% upkeep per year, next bill in %d months",
        tostring(settings.enabled), FleetTaxBilling.isYearly() and "yearly" or "monthly",
        settings.taxRatePerYear * 100, settings.upkeepRatePerYear * 100, FleetTaxBilling.getMonthsToBill()) }
    for farmId, bill in pairs(FleetTax.calculate(numMonths, not FarmAccess.isServer() and FarmAccess.getLocalFarmId() or nil)) do
        table.insert(lines, string.format("  farm %d: %d machines (%d idle, %d under a roof), %s for %d months", farmId,
            bill.numVehicles, bill.numIdle, bill.numSheltered, Formatter.money(bill.sum), numMonths))
    end
    return table.concat(lines, "\n")
end

local function describeVehicle()
    local vehicle = g_localPlayer ~= nil and g_localPlayer:getCurrentVehicle() or nil
    if vehicle == nil then
        return "Enter a vehicle first."
    elseif not FleetTax.isTaxable(vehicle) then
        return vehicle:getFullName() .. " is not taxed."
    end
    return string.format("%s: value %s, %s per month", vehicle:getFullName(), Formatter.money(FleetTax.getValue(vehicle)),
        Formatter.money((FleetTax.getMonthlyCosts(vehicle))))
end

function FleetTaxBilling.start()
    savedTimes = {}
    FleetTaxBilling.monthsSinceBill = 0
    if FarmAccess.isServer() then
        loadState()
    end
    ConsoleCommands.add("fsStatus", "Shows the fleet tax and the next bill", getStatus)
    ConsoleCommands.add("fsVehicle", "Shows the fleet tax of the current vehicle", describeVehicle)
end
