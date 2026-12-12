-- Keeps an account for every machine: costs, fuel, area and time, per year and in total.

MachineAccounts = {}

--- Costs and amounts of an account with the name of their attribute in the savegame.
MachineAccounts.FIELDS = {
    { key = "ha", attribute = "ha" },
    { key = "towedHa", attribute = "haGezogen" },
    { key = "repair", attribute = "reparatur" },
    { key = "fleetTax", attribute = "fuhrpark" },
    { key = "upkeep", attribute = "unterhalt" },
    { key = "leasing", attribute = "leasing" },
    { key = "days", attribute = "tage" },
    { key = "wages", attribute = "loehne" },
    { key = "supplies", attribute = "betriebsmittel" },
}

MachineAccounts.REPAIR = "repair"
MachineAccounts.FLEET_TAX = "fleetTax"

MachineAccounts.MS_PER_HOUR = 3600000

--- Operating time below which a machine counts as new.
local NEW_MACHINE_MS = 60000
--- What the game charges a helper for fuel, compared with the price per liter.
local HELPER_FUEL_FACTOR = 1.5
local CHECK_INTERVAL_MS = 10000
local MAX_MISSED_DAYS = 31

local lastDay = nil
local checkTimer = 0

function MachineAccounts.isRecording()
    return EconomySettings.economy.machineAccountsEnabled
end

--- Returns whether a machine has an account and belongs to the farm of a player.
function MachineAccounts.isRecorded(vehicle)
    return vehicle ~= nil and vehicle.machineAccount ~= nil and not vehicle.isDeleted
        and (vehicle.propertyState == VehiclePropertyState.OWNED or vehicle.propertyState == VehiclePropertyState.LEASED)
        and FarmAccess.isPlayerFarm(vehicle:getOwnerFarmId())
end

--- Returns the value without the costs of open repairs. Leased machines have none.
function MachineAccounts.getValue(vehicle)
    if FleetTax.isLeased(vehicle) then
        return 0
    end
    return RepairEconomics.getResaleValue(vehicle) or vehicle:getPrice()
end

--- Creates an empty account, year 0 is the one over the whole life of the machine.
function MachineAccounts.createAccount(year, startMs, startValue)
    local account = { year = year, isUsed = false, startMs = startMs, endMs = -1, startValue = startValue, endValue = -1, fuel = {} }
    for _, field in ipairs(MachineAccounts.FIELDS) do
        account[field.key] = 0
    end
    return account
end

local function getTotal(vehicle)
    local accounts = vehicle.machineAccount
    if accounts.total == nil then
        local isNew = vehicle.operatingTime < NEW_MACHINE_MS
        local value = MachineAccounts.getValue(vehicle)
        if isNew and vehicle.age == 0 and not FleetTax.isLeased(vehicle) then
            value = vehicle:getPrice()
        end
        accounts.total = MachineAccounts.createAccount(0, vehicle.operatingTime, value)
        accounts.total.isUsed = not isNew
    end
    return accounts.total
end

--- Returns the account of this year. A new one closes the last year and drops older ones.
function MachineAccounts.getYearAccount(vehicle)
    local total = getTotal(vehicle)
    local years = vehicle.machineAccount.years
    local year = GameClock.getYear()
    if years[year] ~= nil then
        return years[year]
    end

    local value = MachineAccounts.getValue(vehicle)
    local startValue = value
    if next(years) == nil and total.startMs == vehicle.operatingTime then
        startValue = total.startValue
    end
    for oldYear, account in pairs(years) do
        if account.endMs < 0 then
            account.endMs, account.endValue = vehicle.operatingTime, value
        end
        if oldYear < year - 1 or oldYear > year then
            years[oldYear] = nil
        end
    end
    years[year] = MachineAccounts.createAccount(year, vehicle.operatingTime, startValue)
    return years[year]
end

--- Adds to a field of the account, for example MachineAccounts.REPAIR.
function MachineAccounts.bookCost(vehicle, field, amount)
    if amount > 0 and MachineAccounts.isRecording() and MachineAccounts.isRecorded(vehicle) then
        for _, account in ipairs({ getTotal(vehicle), MachineAccounts.getYearAccount(vehicle) }) do
            account[field] = account[field] + amount
        end
    end
end

function MachineAccounts.bookFuel(vehicle, fillType, liters, costs)
    if liters > 0 and MachineAccounts.isRecording() and MachineAccounts.isRecorded(vehicle) then
        local name = g_fillTypeManager:getFillTypeNameByIndex(fillType)
        for _, account in ipairs({ getTotal(vehicle), MachineAccounts.getYearAccount(vehicle) }) do
            local entry = account.fuel[name] or { liters = 0, costs = 0 }
            account.fuel[name] = entry
            entry.liters = entry.liters + liters
            entry.costs = entry.costs + costs
        end
    end
end

--- Writes a payment into the account of the machine that caused it. Repairs and taxes are
--- booked by their own modules.
function MachineAccounts.book(farmId, moneyType, amount)
    local vehicle = BookingContext.vehicle
    if vehicle == nil or amount >= 0 then
        return
    end
    if moneyType == MoneyType.PURCHASE_FUEL then
        local price = g_currentMission.economyManager:getCostPerLiter(FillType.DIESEL) * HELPER_FUEL_FACTOR
        MachineAccounts.bookFuel(vehicle, FillType.DIESEL, price > 0 and -amount / price or 0, -amount)
    elseif moneyType == MoneyType.AI then
        MachineAccounts.bookCost(vehicle, "wages", -amount)
    elseif MoneyTypes.isOperatingSupply(moneyType) then
        MachineAccounts.bookCost(vehicle, "supplies", -amount)
    end
end

--- Returns the leasing rates per day and per operating hour.
function MachineAccounts.getLeasingRates(vehicle)
    local price = vehicle:getPrice()
    local storeItem = g_storeManager:getItemByXMLFilename(vehicle.configFileName)
    local hourFactor = storeItem ~= nil and storeItem.runningLeasingFactor or EconomyManager.DEFAULT_RUNNING_LEASING_FACTOR or 0
    return price * (EconomyManager.PER_DAY_LEASING_FACTOR or 0), price * hourFactor
end

--- The game books leasing for all machines of a farm at once, so the share is counted here.
local function countLeasing(vehicle, numDays)
    local perDay, perHour = MachineAccounts.getLeasingRates(vehicle)
    local lastMs = vehicle.machineAccount.lastLeasingMs or vehicle.operatingTime
    vehicle.machineAccount.lastLeasingMs = vehicle.operatingTime
    local hours = math.max(0, vehicle.operatingTime - lastMs) / MachineAccounts.MS_PER_HOUR
    MachineAccounts.bookCost(vehicle, "leasing", perDay * numDays + perHour * hours)
end

local function countDays()
    local day = GameClock.getDay()
    local numDays = lastDay ~= nil and math.max(0, math.min(day - lastDay, MAX_MISSED_DAYS)) or 0
    lastDay = day
    return numDays
end

--- Counts days and leasing of all machines. Runs on the server.
function MachineAccounts.update(dt)
    checkTimer = checkTimer + dt
    if checkTimer < CHECK_INTERVAL_MS then
        return
    end
    checkTimer = 0
    local numDays = countDays()
    if not MachineAccounts.isRecording() then
        return
    end
    for _, vehicle in ipairs(g_currentMission.vehicleSystem.vehicles) do
        if MachineAccounts.isRecorded(vehicle) then
            MachineAccounts.getYearAccount(vehicle)
            MachineAccounts.bookCost(vehicle, "days", numDays)
            if FleetTax.isLeased(vehicle) then
                countLeasing(vehicle, numDays)
            end
        end
    end
end

function MachineAccounts.reset()
    lastDay, checkTimer = nil, 0
end
