-- Adds up income and expenses per month and compares them with the year before.

AnnualReport = {}

local FILENAME = "FS25_FarmEconomy_Bericht.xml"
local ROOT = "farmEconomyBericht"

--- Books by farm: recordedFrom, lastYearRecordedFrom, hasLastYear and the months of year,
--- lastYear, snapshots and lastYearSnapshots.
local books = {}

--- Reports received for the display by farm.
AnnualReport.packets = {}

local function getBook(farmId)
    local book = books[farmId]
    if book == nil then
        book = { recordedFrom = GameClock.getPeriod(), lastYearRecordedFrom = 1, hasLastYear = false,
            year = {}, lastYear = {}, snapshots = {}, lastYearSnapshots = {} }
        books[farmId] = book
    end
    return book
end

function AnnualReport.book(farmId, moneyType, amount)
    local group = ReportGroups.getGroup(moneyType, amount)
    if group == ReportGroups.LOAN then
        return
    end
    local book = getBook(farmId)
    local period = GameClock.getPeriod()
    local month = book.year[period] or {}
    book.year[period] = month
    month[group] = (month[group] or 0) + amount
end

local function getSum(months, group, from, to)
    local sum = 0
    for period = from, to do
        sum = sum + (months[period] ~= nil and months[period][group] or 0)
    end
    return sum
end

local function storeSnapshots(onlyMissing)
    local period = GameClock.getPeriod()
    for _, farmId in ipairs(FarmAccess.getPlayerFarmIds()) do
        local book = getBook(farmId)
        if not onlyMissing or book.snapshots[period] == nil then
            book.snapshots[period] = FarmSnapshot.create(farmId)
        end
    end
end

--- Stores the property of this month if the savegame has none yet.
function AnnualReport.onMissionStarted()
    storeSnapshots(true)
end

function AnnualReport.onPeriodChanged(period, lastPeriod)
    if period < lastPeriod then
        for _, book in pairs(books) do
            book.lastYear, book.lastYearSnapshots = book.year, book.snapshots
            book.lastYearRecordedFrom, book.hasLastYear = book.recordedFrom, true
            book.year, book.snapshots, book.recordedFrom = {}, {}, 1
        end
    end
    storeSnapshots(false)
end

--- Builds the report from the start of the recording to this month. The year before is only
--- compared over the months both years have.
function AnnualReport.createPacket(farmId)
    local book = getBook(farmId)
    local to = GameClock.getPeriod()
    local from = math.min(book.recordedFrom, to)
    local hasComparison = false
    if book.hasLastYear then
        local shared = math.max(book.recordedFrom, book.lastYearRecordedFrom)
        if shared <= to then
            from, hasComparison = shared, true
        end
    end

    local before = book.hasLastYear and book.lastYearSnapshots[to] or nil
    local packet = { farmId = farmId, from = from, to = to, hasComparison = hasComparison,
        hasSnapshotComparison = before ~= nil, groups = {}, snapshot = {}, lastYearSnapshot = {} }
    for i, group in ipairs(ReportGroups.LIST) do
        packet.groups[i] = {
            now = getSum(book.year, group.id, from, to),
            lastYear = hasComparison and getSum(book.lastYear, group.id, from, to) or 0,
        }
    end
    local now = FarmSnapshot.create(farmId)
    for i, value in ipairs(FarmSnapshot.VALUES) do
        packet.snapshot[i] = now[value.key]
        packet.lastYearSnapshot[i] = before ~= nil and before[value.key] or 0
    end
    return packet
end

function AnnualReport.request(farmId)
    FarmDataRequest.send(FarmDataRequest.REPORT, farmId)
end

function AnnualReport.receive(packet)
    AnnualReport.packets[packet.farmId] = packet
    PublicInterface.onReport(packet)
    FarmTablet.onDataReceived(packet.farmId)
end

local GROUP_VALUES, SNAPSHOT_VALUES = {}, FarmSnapshot.VALUES
for _, group in ipairs(ReportGroups.LIST) do
    table.insert(GROUP_VALUES, { key = group.id, attribute = group.id })
end

local function writeMonths(xmlFile, key, months, values)
    local i = 0
    for period = 1, GameClock.MONTHS_PER_YEAR do
        local month = months[period]
        if month ~= nil then
            local monthKey = string.format("%s.monat(%d)", key, i)
            xmlFile:setInt(monthKey .. "#nr", period)
            for _, value in ipairs(values) do
                local amount = month[value.key] or 0
                if amount ~= 0 then
                    xmlFile:setFloat(monthKey .. "#" .. value.attribute, amount)
                end
            end
            i = i + 1
        end
    end
end

--- Months that are already there are added up, single player savegames merge all farms.
local function readMonths(xmlFile, key, values, months)
    xmlFile:iterate(key .. ".monat", function(_, monthKey)
        local period = xmlFile:getInt(monthKey .. "#nr", 0)
        local month = months[period] or {}
        months[period] = month
        for _, value in ipairs(values) do
            local amount = xmlFile:getFloat(monthKey .. "#" .. value.attribute)
            if amount ~= nil then
                month[value.key] = (month[value.key] or 0) + amount
            end
        end
    end)
end

function AnnualReport.save()
    SavegameStore.write(FILENAME, ROOT, function(xmlFile)
        xmlFile:setInt(ROOT .. "#letztePeriode", GameClock.getPeriod())
        local i = 0
        for farmId, book in pairs(books) do
            local key = string.format("%s.farm(%d)", ROOT, i)
            xmlFile:setInt(key .. "#id", farmId)
            xmlFile:setInt(key .. "#erfasstAb", book.recordedFrom)
            xmlFile:setInt(key .. "#vorjahrErfasstAb", book.lastYearRecordedFrom)
            xmlFile:setBool(key .. "#hatVorjahr", book.hasLastYear)
            writeMonths(xmlFile, key .. ".jahr", book.year, GROUP_VALUES)
            writeMonths(xmlFile, key .. ".vorjahr", book.lastYear, GROUP_VALUES)
            writeMonths(xmlFile, key .. ".stand", book.snapshots, SNAPSHOT_VALUES)
            writeMonths(xmlFile, key .. ".vorjahrStand", book.lastYearSnapshots, SNAPSHOT_VALUES)
            i = i + 1
        end
    end)
end

local function readBook(xmlFile, key, farmId)
    local isNew = books[farmId] == nil
    local book = getBook(farmId)
    local recordedFrom = xmlFile:getInt(key .. "#erfasstAb", 1)
    local lastYearRecordedFrom = xmlFile:getInt(key .. "#vorjahrErfasstAb", 1)
    book.recordedFrom = isNew and recordedFrom or math.min(book.recordedFrom, recordedFrom)
    book.lastYearRecordedFrom = isNew and lastYearRecordedFrom or math.min(book.lastYearRecordedFrom, lastYearRecordedFrom)
    book.hasLastYear = book.hasLastYear or xmlFile:getBool(key .. "#hatVorjahr", false)
    readMonths(xmlFile, key .. ".jahr", GROUP_VALUES, book.year)
    readMonths(xmlFile, key .. ".vorjahr", GROUP_VALUES, book.lastYear)
    readMonths(xmlFile, key .. ".stand", SNAPSHOT_VALUES, book.snapshots)
    readMonths(xmlFile, key .. ".vorjahrStand", SNAPSHOT_VALUES, book.lastYearSnapshots)
end

function AnnualReport.load()
    local xmlFile = SavegameStore.open(FILENAME)
    if xmlFile == nil then
        return
    end
    local singleplayerFarmId = FarmAccess.getSingleplayerFarmId()
    xmlFile:iterate(ROOT .. ".farm", function(_, key)
        readBook(xmlFile, key, singleplayerFarmId or xmlFile:getInt(key .. "#id", 1))
    end)
    xmlFile:delete()
end

function AnnualReport.start()
    FarmDataRequest.register(FarmDataRequest.REPORT, AnnualReport.createPacket, AnnualReportEvent, AnnualReport.receive)
    if FarmAccess.isServer() then
        AnnualReport.load()
    end
end

function AnnualReport.onFarmDeleted(farmId)
    books[farmId] = nil
end

function AnnualReport.reset()
    books = {}
    AnnualReport.packets = {}
end
