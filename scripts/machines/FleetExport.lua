-- Writes the machines of every farm into the settings folder of the mod, for spreadsheets and
-- for the browser. The server writes all farms, every player gets the file of the own farm.

FleetExport = {}

local ROOT = "farmEconomyFuhrpark"
local FOLDER = "Fuhrpark"
local CLIENT_FOLDER = "Mehrspieler"
local VERSION = 1

--- Minutes between two exports by the value of the setting, 1 only exports while saving.
local INTERVALS = { [2] = 5, [3] = 15, [4] = 60 }
local MS_PER_MINUTE = 60000

local settingsDirectory = g_currentModSettingsDirectory
local timer = 0

--- Creates the folder of the export and returns its path.
local function createFolders(name)
    local directory = settingsDirectory .. FOLDER
    createFolder(settingsDirectory)
    createFolder(directory)
    createFolder(directory .. "/" .. name)
    return directory .. "/" .. name
end

local function getSavegameName()
    local directory = SavegameStore.getDirectory()
    return directory ~= nil and string.match(directory, "([^/\\]+)[/\\]*$") or nil
end

local function getFilename(directory, farmId, extension)
    return string.format("%s/Hof_%02d.%s", directory, farmId, extension)
end

local function createReport(farmId)
    return {
        farmId = farmId,
        farmName = FarmAccess.getFarmName(farmId),
        savegame = getSavegameName() or "",
        year = GameClock.getYear(),
        month = GameClock.getPeriod(),
        day = GameClock.getDayInPeriod(),
        time = GameClock.getTimeText(),
        rows = {},
    }
end

local function sortRows(report)
    table.sort(report.rows, function(a, b)
        if a.category ~= b.category then
            return a.category < b.category
        end
        return a.name < b.name
    end)
end

--- Builds the whole report at once for a player who asks for it.
function FleetExport.createPacket(farmId)
    local report = createReport(farmId)
    for _, vehicle in ipairs(MachineReport.getVehicles(farmId)) do
        table.insert(report.rows, FleetExportRow.create(vehicle))
    end
    sortRows(report)
    return report
end

local function setNumbers(xmlFile, key, fields, values)
    for _, field in ipairs(fields) do
        local value = values[field.key]
        if value ~= nil then
            if field.digits == 0 then
                xmlFile:setInt(key .. "#" .. field.attribute, Formatter.round(value))
            else
                xmlFile:setFloat(key .. "#" .. field.attribute, Formatter.round(value, 10 ^ -field.digits))
            end
        end
    end
end

local function writeRow(xmlFile, key, row)
    for _, field in ipairs(FleetExportFields.TEXTS) do
        xmlFile:setString(key .. "#" .. field.attribute, row[field.key])
    end
    setNumbers(xmlFile, key, FleetExportFields.NUMBERS, row)
    for i, costs in ipairs(row.costs) do
        local costKey = string.format("%s.kosten(%d)", key, i - 1)
        xmlFile:setString(costKey .. "#zeitraum", MachineReport.PERIOD_IDS[costs.period])
        setNumbers(xmlFile, costKey, FleetExportFields.COSTS, costs)
    end
end

local function writeSums(xmlFile, rows)
    local numLeased, price, value, hours = 0, 0, 0, 0
    for _, row in ipairs(rows) do
        numLeased = numLeased + (row.status == FleetExportFields.STATUS_LEASED and 1 or 0)
        price, value, hours = price + row.price, value + row.value, hours + row.hours
    end
    local key = ROOT .. ".fahrzeuge"
    xmlFile:setInt(key .. "#anzahl", #rows)
    xmlFile:setInt(key .. "#eigen", #rows - numLeased)
    xmlFile:setInt(key .. "#geleast", numLeased)
    xmlFile:setInt(key .. "#kaufpreis", Formatter.round(price))
    xmlFile:setInt(key .. "#zeitwert", Formatter.round(value))
    xmlFile:setFloat(key .. "#betriebsstunden", Formatter.round(hours, 0.1))
end

local function writeFiles(directory, report)
    local xmlFile = XMLFile.create("farmEconomyFleet", getFilename(directory, report.farmId, "xml"), ROOT)
    if xmlFile == nil then
        return
    end
    xmlFile:setInt(ROOT .. "#version", VERSION)
    xmlFile:setInt(ROOT .. ".hof#id", report.farmId)
    xmlFile:setString(ROOT .. ".hof#name", report.farmName)
    xmlFile:setString(ROOT .. ".hof#spielstand", report.savegame)
    xmlFile:setInt(ROOT .. ".stand#spieljahr", report.year)
    xmlFile:setInt(ROOT .. ".stand#monat", report.month)
    xmlFile:setInt(ROOT .. ".stand#tag", report.day)
    xmlFile:setString(ROOT .. ".stand#uhrzeit", report.time)
    xmlFile:setString(ROOT .. ".stand#geschrieben", getDate("%Y-%m-%d %H:%M:%S"))
    for i, row in ipairs(report.rows) do
        writeRow(xmlFile, string.format("%s.fahrzeuge.fahrzeug(%d)", ROOT, i - 1), row)
    end
    writeSums(xmlFile, report.rows)
    xmlFile:save()
    xmlFile:delete()
    SavegameStore.writeText(getFilename(directory, report.farmId, "html"), FleetPage.build(report))
end

--- Returns a job that reads one machine per step, then writes the files and sends the report.
local function createJob(directory, farmId)
    local report = createReport(farmId)
    local vehicles = MachineReport.getVehicles(farmId)
    local position = 0
    return function()
        position = position + 1
        local vehicle = vehicles[position]
        if vehicle ~= nil then
            if MachineAccounts.isRecorded(vehicle) then
                table.insert(report.rows, FleetExportRow.create(vehicle))
            end
            return false
        elseif position == #vehicles + 1 then
            sortRows(report)
            writeFiles(directory, report)
            return false
        end
        FarmAccess.forEachConnection(farmId, function(connection)
            connection:sendEvent(FleetExportEvent.new(report))
        end)
        return true
    end
end

--- Starts the export of all farms. Returns the folder, or nil for a game that was never saved.
function FleetExport.run()
    local savegame = getSavegameName()
    if savegame == nil then
        return nil
    end
    timer = 0
    local directory = createFolders(savegame)
    for _, farmId in ipairs(FarmAccess.getPlayerFarmIds()) do
        FrameQueue.add("fleetExport" .. farmId, createJob(directory, farmId))
    end
    return directory
end

function FleetExport.onSave()
    if EconomySettings.economy.fleetExport > 0 then
        FleetExport.run()
    end
end

function FleetExport.update(dt)
    local minutes = INTERVALS[EconomySettings.economy.fleetExport]
    timer = timer + dt
    if minutes ~= nil and timer >= minutes * MS_PER_MINUTE then
        FleetExport.run()
    end
end

--- Writes the report of the server on the computer of a player.
function FleetExport.receive(report)
    if not FarmAccess.isServer() then
        local directory = createFolders(CLIENT_FOLDER)
        writeFiles(directory, report)
        Logging.info("[FarmEconomy] Fleet export: %s", getFilename(directory, report.farmId, "xml"))
    end
end

local function exportNow()
    if FarmAccess.isServer() then
        local directory = FleetExport.run()
        return directory ~= nil and "Fleet export to " .. directory or "Please save the game once before."
    end
    local farmId = FarmAccess.getLocalFarmId()
    if farmId == nil then
        return "You are not part of a farm."
    end
    FarmDataRequest.send(FarmDataRequest.FLEET_EXPORT, farmId)
    return "The server sends the fleet, the file is written to " .. createFolders(CLIENT_FOLDER)
end

function FleetExport.start()
    FarmDataRequest.register(FarmDataRequest.FLEET_EXPORT, FleetExport.createPacket, FleetExportEvent, FleetExport.receive)
    ConsoleCommands.add("aoFuhrparkExport", "Writes the machines of the farm into a file", exportNow)
end

function FleetExport.reset()
    timer = 0
end
