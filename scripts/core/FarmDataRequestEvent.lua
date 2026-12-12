-- Asks the server for the numbers of a farm.

FarmDataRequestEvent = {}
local FarmDataRequestEvent_mt = Class(FarmDataRequestEvent, Event)

InitEventClass(FarmDataRequestEvent, "FarmDataRequestEvent")

function FarmDataRequestEvent.emptyNew()
    return Event.new(FarmDataRequestEvent_mt)
end

function FarmDataRequestEvent.new(kind, farmId, argument)
    local self = FarmDataRequestEvent.emptyNew()
    self.kind = kind
    self.farmId = farmId
    self.argument = argument
    return self
end

function FarmDataRequestEvent:writeStream(streamId, connection)
    streamWriteUInt8(streamId, self.kind)
    streamWriteUInt8(streamId, self.farmId)
    streamWriteInt32(streamId, self.argument)
end

function FarmDataRequestEvent:readStream(streamId, connection)
    self.kind = streamReadUInt8(streamId)
    self.farmId = streamReadUInt8(streamId)
    self.argument = streamReadInt32(streamId)
    self:run(connection)
end

function FarmDataRequestEvent:run(connection)
    if not connection:getIsServer() then
        FarmDataRequest.answer(connection, self.kind, self.farmId, self.argument)
    end
end
