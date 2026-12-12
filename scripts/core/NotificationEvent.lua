-- Brings a message to the players of a farm.

NotificationEvent = {}
local NotificationEvent_mt = Class(NotificationEvent, Event)

InitEventClass(NotificationEvent, "NotificationEvent")

function NotificationEvent.emptyNew()
    return Event.new(NotificationEvent_mt)
end

function NotificationEvent.new(key, values)
    local self = NotificationEvent.emptyNew()
    self.key = key
    self.values = values
    return self
end

function NotificationEvent:writeStream(streamId, connection)
    streamWriteString(streamId, self.key)
    streamWriteUInt8(streamId, #self.values)
    for _, value in ipairs(self.values) do
        streamWriteUInt8(streamId, value[1])
        if Notifier.isText(value[1]) then
            streamWriteString(streamId, value[2])
        else
            streamWriteFloat32(streamId, value[2])
        end
    end
end

function NotificationEvent:readStream(streamId, connection)
    self.key = streamReadString(streamId)
    self.values = {}
    for i = 1, streamReadUInt8(streamId) do
        local kind = streamReadUInt8(streamId)
        local value
        if Notifier.isText(kind) then
            value = streamReadString(streamId)
        else
            value = streamReadFloat32(streamId)
        end
        self.values[i] = { kind, value }
    end
    self:run(connection)
end

function NotificationEvent:run(connection)
    if connection:getIsServer() then
        Notifier.show(self.key, self.values)
    end
end
