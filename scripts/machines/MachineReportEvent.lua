-- Carries the numbers of all machines of a farm to a player.

MachineReportEvent = {}
local MachineReportEvent_mt = Class(MachineReportEvent, Event)

InitEventClass(MachineReportEvent, "MachineReportEvent")

function MachineReportEvent.emptyNew()
    return Event.new(MachineReportEvent_mt)
end

function MachineReportEvent.new(packet)
    local self = MachineReportEvent.emptyNew()
    self.packet = packet
    return self
end

local function writeEntry(streamId, entry)
    NetworkUtil.writeNodeObject(streamId, entry.vehicle)
    streamWriteString(streamId, entry.name)
    streamWriteBool(streamId, entry.isLeased)
    streamWriteBool(streamId, entry.hasMotor)
    streamWriteBool(streamId, entry.isUsed)
    for _, field in ipairs(MachineReport.FIELDS) do
        streamWriteFloat32(streamId, entry[field])
    end
    streamWriteUInt8(streamId, #entry.fuel)
    for _, fuel in ipairs(entry.fuel) do
        streamWriteString(streamId, fuel.name)
        streamWriteFloat32(streamId, fuel.liters)
        streamWriteFloat32(streamId, fuel.costs)
    end
end

local function readEntry(streamId)
    local entry = { fuel = {} }
    entry.vehicle = NetworkUtil.readNodeObject(streamId)
    entry.name = streamReadString(streamId)
    entry.isLeased = streamReadBool(streamId)
    entry.hasMotor = streamReadBool(streamId)
    entry.isUsed = streamReadBool(streamId)
    for _, field in ipairs(MachineReport.FIELDS) do
        entry[field] = streamReadFloat32(streamId)
    end
    for i = 1, streamReadUInt8(streamId) do
        local fuel = { name = streamReadString(streamId) }
        fuel.liters = streamReadFloat32(streamId)
        fuel.costs = streamReadFloat32(streamId)
        entry.fuel[i] = fuel
    end
    return entry
end

function MachineReportEvent:writeStream(streamId, connection)
    local packet = self.packet
    streamWriteUInt8(streamId, packet.farmId)
    streamWriteUInt8(streamId, packet.period)
    streamWriteBool(streamId, packet.isRecording)
    streamWriteUInt16(streamId, #packet.entries)
    for _, entry in ipairs(packet.entries) do
        writeEntry(streamId, entry)
    end
end

function MachineReportEvent:readStream(streamId, connection)
    local packet = { entries = {} }
    packet.farmId = streamReadUInt8(streamId)
    packet.period = streamReadUInt8(streamId)
    packet.isRecording = streamReadBool(streamId)
    for i = 1, streamReadUInt16(streamId) do
        packet.entries[i] = readEntry(streamId)
    end
    self.packet = packet
    self:run(connection)
end

function MachineReportEvent:run(connection)
    if connection:getIsServer() then
        FarmDataRequest.receive(FarmDataRequest.MACHINES, self.packet)
    end
end
