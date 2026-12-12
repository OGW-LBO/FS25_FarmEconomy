-- Carries the annual report of a farm to a player.

AnnualReportEvent = {}
local AnnualReportEvent_mt = Class(AnnualReportEvent, Event)

InitEventClass(AnnualReportEvent, "AnnualReportEvent")

function AnnualReportEvent.emptyNew()
    return Event.new(AnnualReportEvent_mt)
end

function AnnualReportEvent.new(packet)
    local self = AnnualReportEvent.emptyNew()
    self.packet = packet
    return self
end

function AnnualReportEvent:writeStream(streamId, connection)
    local packet = self.packet
    streamWriteUInt8(streamId, packet.farmId)
    streamWriteUInt8(streamId, packet.from)
    streamWriteUInt8(streamId, packet.to)
    streamWriteBool(streamId, packet.hasComparison)
    streamWriteBool(streamId, packet.hasSnapshotComparison)
    for i in ipairs(ReportGroups.LIST) do
        streamWriteFloat32(streamId, packet.groups[i].now)
        streamWriteFloat32(streamId, packet.groups[i].lastYear)
    end
    for i in ipairs(FarmSnapshot.VALUES) do
        streamWriteFloat32(streamId, packet.snapshot[i])
        streamWriteFloat32(streamId, packet.lastYearSnapshot[i])
    end
end

function AnnualReportEvent:readStream(streamId, connection)
    local packet = { groups = {}, snapshot = {}, lastYearSnapshot = {} }
    packet.farmId = streamReadUInt8(streamId)
    packet.from = streamReadUInt8(streamId)
    packet.to = streamReadUInt8(streamId)
    packet.hasComparison = streamReadBool(streamId)
    packet.hasSnapshotComparison = streamReadBool(streamId)
    for i in ipairs(ReportGroups.LIST) do
        local now = streamReadFloat32(streamId)
        packet.groups[i] = { now = now, lastYear = streamReadFloat32(streamId) }
    end
    for i in ipairs(FarmSnapshot.VALUES) do
        packet.snapshot[i] = streamReadFloat32(streamId)
        packet.lastYearSnapshot[i] = streamReadFloat32(streamId)
    end
    self.packet = packet
    self:run(connection)
end

function AnnualReportEvent:run(connection)
    if connection:getIsServer() then
        FarmDataRequest.receive(FarmDataRequest.REPORT, self.packet)
    end
end
