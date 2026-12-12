-- Brings the numbers of a farm to the screen of a player. The server checks in one place who
-- may see them, clients ask with an event and get the answer of the module.

FarmDataRequest = {}

FarmDataRequest.REPORT = 1
FarmDataRequest.CHARGES = 2
FarmDataRequest.CASH_BOOK = 3
FarmDataRequest.MACHINES = 4
FarmDataRequest.FLEET_EXPORT = 5

local providers = {}

--- Registers a kind of data.
-- create(farmId, argument) builds the packet on the server, event is the class that carries it
-- and receive(packet) takes it on the computer of the player.
function FarmDataRequest.register(kind, create, event, receive)
    providers[kind] = { create = create, event = event, receive = receive }
end

--- Asks for the data of a farm. argument is a whole number the module understands.
function FarmDataRequest.send(kind, farmId, argument)
    if farmId == nil then
        return
    end
    if FarmAccess.isServer() then
        local provider = providers[kind]
        provider.receive(provider.create(farmId, argument or 0))
    else
        g_client:getServerConnection():sendEvent(FarmDataRequestEvent.new(kind, farmId, argument or 0))
    end
end

--- Answers a client, unless the player may not see the farm.
function FarmDataRequest.answer(connection, kind, farmId, argument)
    local provider = providers[kind]
    if provider ~= nil and FarmAccess.canView(connection, farmId) then
        connection:sendEvent(provider.event.new(provider.create(farmId, argument)))
    end
end

--- Takes an answer of the server.
function FarmDataRequest.receive(kind, packet)
    providers[kind].receive(packet)
end
