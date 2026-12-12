-- Writes down every payment of the farms. Large ones get a row of their own, small and
-- recurring ones are added up per day, category and vehicle.

CashBook = {}

CashBook.MAX_ROWS = 10000
CashBook.MAX_VIEW_ROWS = 400

--- Rows are dropped in blocks, so the table is not rebuilt with every booking.
local TRIM_BLOCK = 500
local MAX_YEARS = 10
local MAX_VIEW_MONTHS = 24
local MIN_VIEW_AMOUNT = 10

--- Categories that are booked so often that only the sum of a day is of interest.
local DAILY_CATEGORIES = {
    purchaseFuel = true,
    purchaseSeeds = true,
    purchaseFertilizer = true,
    purchaseSaplings = true,
    purchaseWater = true,
    propertyIncome = true,
    vehicleRunningCost = true,
    vehicleLeasingCost = true,
    propertyMaintenance = true,
    productionCosts = true,
}

--- Categories with a title of their own, the order is the one in the network stream.
CashBook.OWN_CATEGORIES = { MoneyTypes.SOURCE_FLEET_TAX, MoneyTypes.SOURCE_PROPERTY_TAX, MoneyTypes.SOURCE_INTEREST }

local OWN_TITLES = {
    [MoneyTypes.SOURCE_FLEET_TAX] = "ao_sec_fuhrpark",
    [MoneyTypes.SOURCE_PROPERTY_TAX] = "ao_sec_grundsteuer",
    [MoneyTypes.SOURCE_INTEREST] = "ao_sec_zins",
}

--- Rows, oldest first: farmId, year, month, day, time, group, category, amount, balance, isSum, vehicle.
CashBook.rows = {}
--- Sums by farm, month key and group.
CashBook.months = {}
--- Sums by farm, year and category.
CashBook.years = {}
--- Books received for the display by farm.
CashBook.packets = {}

local dailySums = {}
local jobSums = {}

function CashBook.getTitle(category, group)
    return OWN_TITLES[category] ~= nil and Formatter.text(OWN_TITLES[category]) or ReportGroups.getTitle(group)
end

local function addTo(root, first, second, third, amount)
    root[first] = root[first] or {}
    root[first][second] = root[first][second] or {}
    local sums = root[first][second]
    sums[third] = (sums[third] or 0) + amount
end

--- Adds to the sums of the month and of the year.
function CashBook.addToSums(farmId, year, month, group, category, amount)
    addTo(CashBook.months, farmId, GameClock.getMonthKey(year, month), group, amount)
    addTo(CashBook.years, farmId, year, category, amount)
end

local function trim()
    if #CashBook.rows <= CashBook.MAX_ROWS then
        return
    end
    local rows = {}
    for i = #CashBook.rows - CashBook.MAX_ROWS + TRIM_BLOCK + 1, #CashBook.rows do
        table.insert(rows, CashBook.rows[i])
    end
    CashBook.rows = rows
end

local function createEntry(farmId, category, group, vehicle)
    return {
        farmId = farmId,
        year = GameClock.getYear(),
        month = GameClock.getPeriod(),
        day = GameClock.getDayInPeriod(),
        category = category,
        group = group,
        amount = 0,
        vehicle = vehicle,
    }
end

local function addRow(entry, isSum)
    if entry.amount ~= 0 then
        entry.time = GameClock.getTimeText()
        entry.isSum = isSum
        if not isSum then
            entry.balance = FarmAccess.getBalance(entry.farmId)
        end
        table.insert(CashBook.rows, entry)
        trim()
    end
end

local function collectForDay(farmId, category, group, vehicle, amount)
    local key = string.format("%d|%s|%s|%s", farmId, category, group, vehicle or "")
    local entry = dailySums[key]
    if entry == nil then
        entry = createEntry(farmId, category, group, vehicle)
        dailySums[key] = entry
    end
    entry.amount = entry.amount + amount
end

local function collectForJob(job, farmId, category, group, vehicle, amount)
    local entry = jobSums[job]
    if entry == nil then
        entry = createEntry(farmId, category, group, vehicle)
        jobSums[job] = entry
    end
    entry.amount = entry.amount + amount
end

--- Writes down a booking. source is set for the bookings of this mod.
function CashBook.book(farmId, moneyType, amount, source)
    if not EconomySettings.economy.cashBookEnabled then
        return
    end
    local isOwn = source ~= nil and OWN_TITLES[source] ~= nil
    local category = isOwn and source or MoneyTypes.getStatistic(moneyType) or "other"
    local group = ReportGroups.getGroup(moneyType, amount)
    local vehicle = BookingContext.vehicle ~= nil and BookingContext.vehicle:getFullName() or nil
    CashBook.addToSums(farmId, GameClock.getYear(), GameClock.getPeriod(), group, category, amount)

    if BookingContext.job ~= nil and moneyType == MoneyType.AI then
        collectForJob(BookingContext.job, farmId, category, group, vehicle, amount)
    elseif not isOwn and (DAILY_CATEGORIES[category] or math.abs(amount) < EconomySettings.economy.cashBookThreshold) then
        collectForDay(farmId, category, group, vehicle, amount)
    else
        local entry = createEntry(farmId, category, group, vehicle)
        entry.amount = amount
        addRow(entry, false)
    end
end

--- Writes the wage of a finished job as one row.
function CashBook.finishJob(job)
    if jobSums[job] ~= nil then
        addRow(jobSums[job], false)
        jobSums[job] = nil
    end
end

--- Turns the sums collected so far into rows.
function CashBook.finishSums()
    local entries = {}
    for _, entry in pairs(dailySums) do
        table.insert(entries, entry)
    end
    table.sort(entries, function(a, b)
        if a.farmId ~= b.farmId then
            return a.farmId < b.farmId
        elseif a.category ~= b.category then
            return a.category < b.category
        end
        return (a.vehicle or "") < (b.vehicle or "")
    end)
    dailySums = {}
    for _, entry in ipairs(entries) do
        addRow(entry, true)
    end
end

--- Running jobs are not part of a savegame, their wages so far are.
function CashBook.finishAll()
    CashBook.finishSums()
    for job in pairs(jobSums) do
        CashBook.finishJob(job)
    end
end

--- Forgets the sums of years that nobody looks at any more.
function CashBook.removeOldYears()
    local firstYear = GameClock.getYear() - MAX_YEARS + 1
    for _, months in pairs(CashBook.months) do
        for key in pairs(months) do
            if key < GameClock.getMonthKey(firstYear, 0) then
                months[key] = nil
            end
        end
    end
    for _, years in pairs(CashBook.years) do
        for year in pairs(years) do
            if year < firstYear then
                years[year] = nil
            end
        end
    end
end

function CashBook.onDayChanged()
    CashBook.finishSums()
    CashBook.removeOldYears()
    CashBookStorage.exportTables()
end

--- Returns the sum of a category in a year.
function CashBook.getCategorySum(farmId, category, year)
    local years = CashBook.years[farmId]
    return years ~= nil and years[year] ~= nil and years[year][category] or 0
end

--- Returns the sum of a group in a year, or in one month of it.
function CashBook.getGroupSum(farmId, group, year, month)
    local sum = 0
    for key, groups in pairs(CashBook.months[farmId] or {}) do
        if math.floor(key / 100) == year and (month == nil or key % 100 == month) then
            sum = sum + (groups[group] or 0)
        end
    end
    return sum
end

local function getViewMonths(farmId)
    local currentKey = GameClock.getMonthKey(GameClock.getYear(), GameClock.getPeriod())
    local months = CashBook.months[farmId] or {}
    local keys = { currentKey }
    for key in pairs(months) do
        if key ~= currentKey then
            table.insert(keys, key)
        end
    end
    table.sort(keys, function(a, b) return a > b end)

    local result = {}
    for i = 1, math.min(#keys, MAX_VIEW_MONTHS) do
        local month = { key = keys[i], year = math.floor(keys[i] / 100), month = keys[i] % 100, values = {} }
        for j, id in ipairs(ReportGroups.IDS) do
            month.values[j] = months[keys[i]] ~= nil and months[keys[i]][id] or 0
        end
        table.insert(result, month)
    end
    return result
end

--- Returns the newest rows of a month and how many there are.
local function getViewRows(farmId, monthKey)
    local rows, count = {}, 0
    for i = #CashBook.rows, 1, -1 do
        local row = CashBook.rows[i]
        if row.farmId == farmId and GameClock.getMonthKey(row.year, row.month) == monthKey
                and math.abs(row.amount) >= MIN_VIEW_AMOUNT then
            count = count + 1
            if count <= CashBook.MAX_VIEW_ROWS then
                table.insert(rows, row)
            end
        end
    end
    return rows, count
end

--- Builds the view of one month, monthKey 0 is the current one.
function CashBook.createPacket(farmId, monthKey)
    local packet = { farmId = farmId, months = getViewMonths(farmId) }
    if monthKey == 0 then
        monthKey = GameClock.getMonthKey(GameClock.getYear(), GameClock.getPeriod())
    end
    packet.monthKey = monthKey
    packet.rows, packet.numRows = getViewRows(farmId, monthKey)
    return packet
end

function CashBook.request(farmId, monthKey)
    FarmDataRequest.send(FarmDataRequest.CASH_BOOK, farmId, monthKey)
end

function CashBook.receive(packet)
    CashBook.packets[packet.farmId] = packet
    FarmTablet.onDataReceived(packet.farmId)
end

local function writeNow()
    if not FarmAccess.isServer() then
        return "Only the server writes the cash book, into the folder of its savegame."
    end
    CashBook.finishSums()
    CashBookStorage.exportTables()
    return string.format("Cash book: enabled=%s, %d rows, at most %d\n  %s", tostring(EconomySettings.economy.cashBookEnabled),
        #CashBook.rows, CashBook.MAX_ROWS, tostring(CashBookStorage.getPath("csv")))
end

function CashBook.start()
    FarmDataRequest.register(FarmDataRequest.CASH_BOOK, CashBook.createPacket, CashBookEvent, CashBook.receive)
    if FarmAccess.isServer() then
        CashBookStorage.load()
        CashBook.removeOldYears()
    end
    ConsoleCommands.add("aoKassenbuch", "Writes the tables of the cash book and shows the path", writeNow)
end

function CashBook.onFarmDeleted(farmId)
    local rows = {}
    for _, row in ipairs(CashBook.rows) do
        if row.farmId ~= farmId then
            table.insert(rows, row)
        end
    end
    CashBook.rows = rows
    CashBook.months[farmId], CashBook.years[farmId] = nil, nil
    for key, entry in pairs(dailySums) do
        if entry.farmId == farmId then
            dailySums[key] = nil
        end
    end
end

function CashBook.reset()
    CashBook.rows, CashBook.months, CashBook.years, CashBook.packets = {}, {}, {}, {}
    dailySums, jobSums = {}, {}
end
