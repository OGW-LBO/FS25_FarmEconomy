-- Money types of other mods that the player keeps out of the books. The list lives in
-- geldarten.xml, next to it the server writes which money types were booked.

MoneyTypeFilter = {}

--- Modes as they are written in the file.
MoneyTypeFilter.SKIP_CASH_BOOK = "kassenbuch"
MoneyTypeFilter.SKIP_ALL = "alles"

local FILENAME = "geldarten.xml"
local ROOT = "geldarten"
local settingsDirectory = g_currentModSettingsDirectory

local entries = {}
local modes = {}
local isReadable = true
local seen = {}
local seenOrder = {}

local function getName(moneyType)
    if type(moneyType) ~= "table" then
        return tostring(moneyType)
    end
    return moneyType.title or moneyType.statistic or "?"
end

--- Entries without a statistic apply to the name and to the statistic of a money type.
local function getKey(name, statistic)
    return statistic ~= "" and name .. "|" .. statistic or name
end

local function getMode(name, statistic)
    return modes[getKey(name, statistic)] or modes[name] or modes[statistic]
end

--- Returns the mode of a money type, or nil when it is booked normally.
function MoneyTypeFilter.getException(moneyType)
    if next(modes) == nil then
        return nil
    end
    return getMode(getName(moneyType), MoneyTypes.getStatistic(moneyType) or "")
end

--- Lists the plain fields, they help to tell similar money types apart.
local function describeFields(moneyType)
    if type(moneyType) ~= "table" then
        return tostring(moneyType)
    end
    local parts = {}
    for key, value in pairs(moneyType) do
        if type(value) == "string" or type(value) == "number" or type(value) == "boolean" then
            table.insert(parts, tostring(key) .. "=" .. tostring(value))
        end
    end
    table.sort(parts)
    return table.concat(parts, ", ")
end

--- Counts a booking for the list in the file.
function MoneyTypeFilter.remember(moneyType, amount)
    if moneyType == nil then
        return
    end
    local entry = seen[moneyType]
    if entry == nil then
        entry = { name = getName(moneyType), statistic = MoneyTypes.getStatistic(moneyType) or "",
            fields = describeFields(moneyType), numBookings = 0, sum = 0 }
        seen[moneyType] = entry
        table.insert(seenOrder, entry)
    end
    entry.numBookings = entry.numBookings + 1
    entry.sum = entry.sum + amount
end

local function getSortedList()
    local list = { unpack(seenOrder) }
    table.sort(list, function(a, b)
        if a.name ~= b.name then
            return a.name < b.name
        end
        return a.statistic < b.statistic
    end)
    return list
end

local function getPath()
    createFolder(settingsDirectory)
    return settingsDirectory .. FILENAME
end

local function readEntries(xmlFile)
    entries, modes = {}, {}
    xmlFile:iterate(ROOT .. ".ausnahme", function(_, key)
        local entry = {
            name = xmlFile:getString(key .. "#name", ""),
            statistic = xmlFile:getString(key .. "#statistik", ""),
            mode = string.lower(xmlFile:getString(key .. "#aus", "")),
        }
        table.insert(entries, entry)
        if entry.name ~= "" and (entry.mode == MoneyTypeFilter.SKIP_CASH_BOOK or entry.mode == MoneyTypeFilter.SKIP_ALL) then
            modes[getKey(entry.name, entry.statistic)] = entry.mode
        else
            Logging.warning("[FarmEconomy] %s: entry '%s' is ignored, 'aus' has to be 'kassenbuch' or 'alles'.", FILENAME, entry.name)
        end
    end)
end

--- Reads the exceptions. A file with a typing error stays untouched and the last list is kept.
function MoneyTypeFilter.load()
    local path = getPath()
    isReadable = true
    if not fileExists(path) then
        return
    end
    local xmlFile = XMLFile.loadIfExists("farmEconomyMoneyTypes", path)
    if xmlFile == nil then
        isReadable = false
        Logging.warning("[FarmEconomy] %s can not be read, the last known list stays in use.", path)
        return
    end
    readEntries(xmlFile)
    xmlFile:delete()
end

--- Reads the exceptions again and writes them back with the money types seen so far.
function MoneyTypeFilter.save()
    MoneyTypeFilter.load()
    local xmlFile = isReadable and XMLFile.create("farmEconomyMoneyTypes", getPath(), ROOT) or nil
    if xmlFile == nil then
        return
    end
    for i, entry in ipairs(entries) do
        local key = string.format("%s.ausnahme(%d)", ROOT, i - 1)
        xmlFile:setString(key .. "#name", entry.name)
        if entry.statistic ~= "" then
            xmlFile:setString(key .. "#statistik", entry.statistic)
        end
        xmlFile:setString(key .. "#aus", entry.mode)
    end
    for i, entry in ipairs(getSortedList()) do
        local key = string.format("%s.gesehen.geldart(%d)", ROOT, i - 1)
        xmlFile:setString(key .. "#name", entry.name)
        xmlFile:setString(key .. "#statistik", entry.statistic)
        xmlFile:setInt(key .. "#buchungen", entry.numBookings)
        xmlFile:setInt(key .. "#summe", Formatter.round(entry.sum))
        xmlFile:setString(key .. "#ausgenommen", getMode(entry.name, entry.statistic) or "")
        xmlFile:setString(key .. "#felder", entry.fields)
    end
    xmlFile:setString(ROOT .. ".gesehen#stand", getDate("%Y-%m-%d %H:%M:%S"))
    xmlFile:save()
    xmlFile:delete()
end

local function listCommand()
    MoneyTypeFilter.save()
    local lines = { "Money types since the start (name | statistic | bookings | sum | exception):" }
    for _, entry in ipairs(getSortedList()) do
        table.insert(lines, string.format("  %s | %s | %d | %.0f | %s", entry.name, entry.statistic,
            entry.numBookings, entry.sum, getMode(entry.name, entry.statistic) or "-"))
    end
    table.insert(lines, string.format("%d exceptions in %s", table.size(modes), getPath()))
    return table.concat(lines, "\n")
end

function MoneyTypeFilter.start()
    MoneyTypeFilter.load()
    for _, name in ipairs({ "aoGeldarten", "hlDumpMoney" }) do
        ConsoleCommands.add(name, "Lists the booked money types and reads geldarten.xml again", listCommand)
    end
end

function MoneyTypeFilter.reset()
    entries, modes, seen, seenOrder = {}, {}, {}, {}
end
