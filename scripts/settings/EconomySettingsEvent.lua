-- Carries changed settings. From a client it is a wish, the server checks the rights.

EconomySettingsEvent = {}
local EconomySettingsEvent_mt = Class(EconomySettingsEvent, Event)

InitEventClass(EconomySettingsEvent, "EconomySettingsEvent")

function EconomySettingsEvent.emptyNew()
    return Event.new(EconomySettingsEvent_mt)
end

--- definitions: the settings to send, with the values they have at this moment.
function EconomySettingsEvent.new(definitions)
    local self = EconomySettingsEvent.emptyNew()
    self.values = {}
    for _, definition in ipairs(definitions) do
        table.insert(self.values, { definition = definition, value = EconomySettings.getValue(definition) })
    end
    return self
end

function EconomySettingsEvent:writeStream(streamId, connection)
    streamWriteUInt8(streamId, #self.values)
    for _, entry in ipairs(self.values) do
        streamWriteUInt8(streamId, entry.definition.index)
        if entry.definition.isBoolean then
            streamWriteBool(streamId, entry.value)
        else
            streamWriteFloat32(streamId, entry.value)
        end
    end
end

function EconomySettingsEvent:readStream(streamId, connection)
    self.values = {}
    for i = 1, streamReadUInt8(streamId) do
        local definition = SettingDefinitions.LIST[streamReadUInt8(streamId)]
        if definition == nil then
            Logging.warning("[FarmEconomy] Unknown setting received.")
            return
        end
        local value
        if definition.isBoolean then
            value = streamReadBool(streamId)
        else
            value = streamReadFloat32(streamId)
        end
        self.values[i] = { definition = definition, value = value }
    end
    self:run(connection)
end

function EconomySettingsEvent:run(connection)
    local isFromClient = not connection:getIsServer()
    if isFromClient and not FarmAccess.isAdmin(connection) then
        connection:sendEvent(EconomySettingsEvent.new(SettingDefinitions.LIST))
        return
    end

    local changed = {}
    for _, entry in ipairs(self.values) do
        if EconomySettings.apply(entry.definition, entry.value) then
            table.insert(changed, entry.definition)
        end
    end
    if isFromClient then
        EconomySettings.distribute(changed)
    else
        EconomySettings.notifyListeners()
    end
end
