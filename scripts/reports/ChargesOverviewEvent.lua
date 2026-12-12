-- Carries the charges of a farm to a player.

ChargesOverviewEvent = {}
local ChargesOverviewEvent_mt = Class(ChargesOverviewEvent, Event)

InitEventClass(ChargesOverviewEvent, "ChargesOverviewEvent")

function ChargesOverviewEvent.emptyNew()
    return Event.new(ChargesOverviewEvent_mt)
end

function ChargesOverviewEvent.new(packet)
    local self = ChargesOverviewEvent.emptyNew()
    self.packet = packet
    return self
end

function ChargesOverviewEvent:writeStream(streamId, connection)
    streamWriteUInt8(streamId, self.packet.farmId)
    for _, field in ipairs(ChargesOverview.FIELDS) do
        streamWriteFloat32(streamId, self.packet[field])
    end
end

function ChargesOverviewEvent:readStream(streamId, connection)
    self.packet = { farmId = streamReadUInt8(streamId) }
    for _, field in ipairs(ChargesOverview.FIELDS) do
        self.packet[field] = streamReadFloat32(streamId)
    end
    self:run(connection)
end

function ChargesOverviewEvent:run(connection)
    if connection:getIsServer() then
        FarmDataRequest.receive(FarmDataRequest.CHARGES, self.packet)
    end
end
