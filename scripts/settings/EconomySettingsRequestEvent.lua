-- A client that has just joined asks for the settings and for what the settings page shows.

EconomySettingsRequestEvent = {}
local EconomySettingsRequestEvent_mt = Class(EconomySettingsRequestEvent, Event)

InitEventClass(EconomySettingsRequestEvent, "EconomySettingsRequestEvent")

function EconomySettingsRequestEvent.emptyNew()
    return Event.new(EconomySettingsRequestEvent_mt)
end

function EconomySettingsRequestEvent.new()
    return EconomySettingsRequestEvent.emptyNew()
end

function EconomySettingsRequestEvent:writeStream(streamId, connection)
end

function EconomySettingsRequestEvent:readStream(streamId, connection)
    self:run(connection)
end

function EconomySettingsRequestEvent:run(connection)
    if not connection:getIsServer() then
        connection:sendEvent(EconomySettingsEvent.new(SettingDefinitions.LIST))
        connection:sendEvent(PriceAutomationEvent.new())
        ProductionSpeed.sendState(connection)
    end
end
