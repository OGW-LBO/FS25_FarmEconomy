-- Files of the cash book: the XML file of the savegame, a table for spreadsheets and a page
-- for the browser. Other programs read them, so names and columns stay as they are.

CashBookStorage = {}

local BASE_NAME = "FS25_FarmEconomy_Kassenbuch."
local ROOT = "farmEconomyKassenbuch"
local CSV_HEADER = "Jahr;Monat;Tag;Zeit;Hof;Gruppe;Kategorie;Text;Betrag;Kontostand;Art;Fahrzeug"

function CashBookStorage.getPath(extension)
    return SavegameStore.getPath(BASE_NAME .. extension)
end

local ESCAPES = { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ["\""] = "&quot;" }

local function escape(text)
    return (string.gsub(text, "[&<>\"]", ESCAPES))
end

--- A row never changes, so its line is built only once.
local function getXmlLine(row)
    if row.xmlLine == nil then
        row.xmlLine = table.concat({
            string.format('    <buchung hof="%d" jahr="%d" monat="%d" tag="%d" zeit="%s"', row.farmId, row.year, row.month, row.day, escape(row.time)),
            string.format(' gruppe="%s" kategorie="%s"', escape(row.group), escape(row.category)),
            string.format(' text="%s" betrag="%.6f"', escape(CashBook.getTitle(row.category, row.group)), row.amount),
            row.balance ~= nil and string.format(' kontostand="%.6f"', row.balance) or "",
            row.isSum and ' tagessumme="true"' or "",
            row.vehicle ~= nil and string.format(' fahrzeug="%s"', escape(row.vehicle)) or "",
            "/>",
        })
    end
    return row.xmlLine
end

--- Adds sums of the form [farmId][time][name]. getTime returns the attributes of the time.
local function addSums(lines, name, sums, attribute, getTime)
    for farmId, times in pairs(sums) do
        for time, values in pairs(times) do
            table.insert(lines, string.format('    <%s hof="%d" %s>', name, farmId, getTime(time)))
            for id, amount in pairs(values) do
                table.insert(lines, string.format('        <wert %s="%s" betrag="%.6f"/>', attribute, escape(id), amount))
            end
            table.insert(lines, string.format("    </%s>", name))
        end
    end
end

--- Writes the file as text. Setting every value of thousands of rows through the XML
--- functions of the game would hold up each save.
local function writeXml()
    local lines = { '<?xml version="1.0" encoding="utf-8" standalone="no"?>', string.format("<%s>", ROOT) }
    for _, row in ipairs(CashBook.rows) do
        table.insert(lines, getXmlLine(row))
    end
    addSums(lines, "monat", CashBook.months, "gruppe", function(monthKey)
        return string.format('jahr="%d" monat="%d"', math.floor(monthKey / 100), monthKey % 100)
    end)
    addSums(lines, "jahr", CashBook.years, "kategorie", function(year)
        return string.format('jahr="%d"', year)
    end)
    table.insert(lines, string.format("</%s>\n", ROOT))
    return SavegameStore.writeText(CashBookStorage.getPath("xml"), table.concat(lines, "\n"))
end

function CashBookStorage.save()
    CashBook.finishAll()
    if not writeXml() then
        Logging.warning("[FarmEconomy] The cash book could not be written.")
    end
    CashBookStorage.exportTables(true)
end

local function readRows(xmlFile, singleplayerFarmId)
    xmlFile:iterate(ROOT .. ".buchung", function(_, key)
        table.insert(CashBook.rows, {
            farmId = singleplayerFarmId or xmlFile:getInt(key .. "#hof", 1),
            year = xmlFile:getInt(key .. "#jahr", 1),
            month = xmlFile:getInt(key .. "#monat", 1),
            day = xmlFile:getInt(key .. "#tag", 0),
            time = xmlFile:getString(key .. "#zeit", ""),
            group = xmlFile:getString(key .. "#gruppe", ""),
            category = xmlFile:getString(key .. "#kategorie", ""),
            amount = xmlFile:getFloat(key .. "#betrag", 0),
            balance = xmlFile:getFloat(key .. "#kontostand"),
            isSum = xmlFile:getBool(key .. "#tagessumme", false),
            vehicle = xmlFile:getString(key .. "#fahrzeug"),
        })
    end)
end

--- Reads sums into root[farmId][time][name].
local function readSums(xmlFile, name, root, attribute, singleplayerFarmId, readTime)
    xmlFile:iterate(ROOT .. "." .. name, function(_, key)
        local farmId = singleplayerFarmId or xmlFile:getInt(key .. "#hof", 1)
        local time = readTime(key)
        root[farmId] = root[farmId] or {}
        local values = root[farmId][time] or {}
        root[farmId][time] = values
        xmlFile:iterate(key .. ".wert", function(_, valueKey)
            local id = xmlFile:getString(valueKey .. "#" .. attribute, "")
            values[id] = (values[id] or 0) + xmlFile:getFloat(valueKey .. "#betrag", 0)
        end)
    end)
end

--- Savegames of older versions have no sums per year, and the first ones none per month.
local function addMissingSums()
    local sums = { months = {}, years = {} }
    local months, years = CashBook.months, CashBook.years
    CashBook.months, CashBook.years = sums.months, sums.years
    for _, row in ipairs(CashBook.rows) do
        CashBook.addToSums(row.farmId, row.year, row.month, row.group, row.category, row.amount)
    end
    CashBook.months = next(months) ~= nil and months or sums.months
    CashBook.years = next(years) ~= nil and years or sums.years
end

function CashBookStorage.load()
    local xmlFile = SavegameStore.open(BASE_NAME .. "xml")
    if xmlFile == nil then
        return
    end
    local singleplayerFarmId = FarmAccess.getSingleplayerFarmId()
    readRows(xmlFile, singleplayerFarmId)
    readSums(xmlFile, "monat", CashBook.months, "gruppe", singleplayerFarmId, function(key)
        return GameClock.getMonthKey(xmlFile:getInt(key .. "#jahr", 1), xmlFile:getInt(key .. "#monat", 1))
    end)
    readSums(xmlFile, "jahr", CashBook.years, "kategorie", singleplayerFarmId, function(key)
        return xmlFile:getInt(key .. "#jahr", 1)
    end)
    xmlFile:delete()
    addMissingSums()
end

local function formatAmount(value)
    return value ~= nil and (string.gsub(string.format("%.2f", value), "%.", ",")) or ""
end

local function clean(text)
    return (string.gsub(text, "[;\r\n\"]", " "))
end

local function getCsvLine(row)
    if row.csvLine == nil then
        row.csvLine = table.concat({
            row.year, row.month, row.day, row.time, row.farmId, row.group, row.category,
            clean(CashBook.getTitle(row.category, row.group)), formatAmount(row.amount), formatAmount(row.balance),
            row.isSum and "Tagessumme" or "Buchung", clean(row.vehicle or ""),
        }, ";")
    end
    return row.csvLine
end

local function writeCsv()
    local lines = { CSV_HEADER }
    for _, row in ipairs(CashBook.rows) do
        table.insert(lines, getCsvLine(row))
    end
    table.insert(lines, "")
    SavegameStore.writeText(CashBookStorage.getPath("csv"), table.concat(lines, "\n"))
end

--- Writes the table at once and the page over the next frames. While the game saves, its
--- folder is still incomplete, isSaving skips that check.
function CashBookStorage.exportTables(isSaving)
    if #CashBook.rows == 0 or not (isSaving or SavegameStore.isWritable()) then
        return
    end
    writeCsv()
    FrameQueue.add("cashBookPage", CashBookPage.createJob(CashBook.rows))
end
