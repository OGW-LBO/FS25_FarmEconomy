-- Carries the fleet export of a farm to a player.

FleetExportEvent = {}
local FleetExportEvent_mt = Class(FleetExportEvent, Event)

InitEventClass(FleetExportEvent, "FleetExportEvent")

--- Stands for a value that is not known.
local UNKNOWN = -1

function FleetExportEvent.emptyNew()
    return Event.new(FleetExportEvent_mt)
end

function FleetExportEvent.new(report)
    local self = FleetExportEvent.emptyNew()
    self.report = report
    return self
end

local function writeNumbers(streamId, fields, values)
    for _, field in ipairs(fields) do
        streamWriteFloat32(streamId, values[field.key] or UNKNOWN)
    end
end

local function readNumbers(streamId, fields, values)
    for _, field in ipairs(fields) do
        local value = streamReadFloat32(streamId)
        if not (field.isOptional and value < 0) then
            values[field.key] = value
        end
    end
end

local function writeRow(streamId, row)
    for _, field in ipairs(FleetExportFields.TEXTS) do
        streamWriteString(streamId, row[field.key])
    end
    writeNumbers(streamId, FleetExportFields.NUMBERS, row)
    streamWriteUInt8(streamId, #row.costs)
    for _, costs in ipairs(row.costs) do
        streamWriteUInt8(streamId, costs.period)
        writeNumbers(streamId, FleetExportFields.COSTS, costs)
    end
end

local function readRow(streamId)
    local row = { costs = {} }
    for _, field in ipairs(FleetExportFields.TEXTS) do
        row[field.key] = streamReadString(streamId)
    end
    readNumbers(streamId, FleetExportFields.NUMBERS, row)
    for i = 1, streamReadUInt8(streamId) do
        local costs = { period = streamReadUInt8(streamId) }
        readNumbers(streamId, FleetExportFields.COSTS, costs)
        row.costs[i] = costs
    end
    return row
end

function FleetExportEvent:writeStream(streamId, connection)
    local report = self.report
    streamWriteUInt8(streamId, report.farmId)
    streamWriteString(streamId, report.farmName)
    streamWriteString(streamId, report.savegame)
    streamWriteInt32(streamId, report.year)
    streamWriteUInt8(streamId, report.month)
    streamWriteUInt8(streamId, report.day)
    streamWriteString(streamId, report.time)
    streamWriteUInt16(streamId, #report.rows)
    for _, row in ipairs(report.rows) do
        writeRow(streamId, row)
    end
end

function FleetExportEvent:readStream(streamId, connection)
    local report = { rows = {} }
    report.farmId = streamReadUInt8(streamId)
    report.farmName = streamReadString(streamId)
    report.savegame = streamReadString(streamId)
    report.year = streamReadInt32(streamId)
    report.month = streamReadUInt8(streamId)
    report.day = streamReadUInt8(streamId)
    report.time = streamReadString(streamId)
    for i = 1, streamReadUInt16(streamId) do
        report.rows[i] = readRow(streamId)
    end
    self.report = report
    self:run(connection)
end

function FleetExportEvent:run(connection)
    if connection:getIsServer() then
        FarmDataRequest.receive(FarmDataRequest.FLEET_EXPORT, self.report)
    end
end
