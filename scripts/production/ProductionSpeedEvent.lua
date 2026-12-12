-- Carries the factors of all buildings to clients, or the wish of an admin to the server.

ProductionSpeedEvent = {}
local ProductionSpeedEvent_mt = Class(ProductionSpeedEvent, Event)

InitEventClass(ProductionSpeedEvent, "ProductionSpeedEvent")

function ProductionSpeedEvent.emptyNew()
    return Event.new(ProductionSpeedEvent_mt)
end

--- list: entries with placeable and factor.
function ProductionSpeedEvent.newState(list)
    local self = ProductionSpeedEvent.emptyNew()
    self.list = list
    return self
end

--- Factor 0 returns the building to the factor for all productions.
function ProductionSpeedEvent.newChange(placeable, factor)
    return ProductionSpeedEvent.newState({ { placeable = placeable, factor = factor } })
end

function ProductionSpeedEvent:writeStream(streamId, connection)
    streamWriteUInt16(streamId, #self.list)
    for _, entry in ipairs(self.list) do
        NetworkUtil.writeNodeObject(streamId, entry.placeable)
        streamWriteFloat32(streamId, entry.factor)
    end
end

function ProductionSpeedEvent:readStream(streamId, connection)
    self.list = {}
    for i = 1, streamReadUInt16(streamId) do
        local placeable = NetworkUtil.readNodeObject(streamId)
        self.list[i] = { placeable = placeable, factor = streamReadFloat32(streamId) }
    end
    self:run(connection)
end

function ProductionSpeedEvent:run(connection)
    if connection:getIsServer() then
        ProductionSpeed.setList(self.list)
    elseif not FarmAccess.isAdmin(connection) then
        ProductionSpeed.sendState(connection)
    else
        for _, entry in ipairs(self.list) do
            if entry.placeable ~= nil and entry.placeable.spec_productionPoint ~= nil then
                ProductionSpeed.change(entry.placeable, entry.factor)
            end
        end
    end
end
