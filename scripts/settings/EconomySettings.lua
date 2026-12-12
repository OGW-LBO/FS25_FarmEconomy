-- The current values of all settings. They belong to the savegame, the server owns them and
-- only admins may change them.

EconomySettings = {
    economy = {},
    fleet = {},
    repair = {},
    helper = {},
}

local listeners = {}

function EconomySettings.setDefaults()
    for _, definition in ipairs(SettingDefinitions.LIST) do
        EconomySettings[definition.group][definition.key] = definition.default
    end
end

function EconomySettings.getValue(definition)
    return EconomySettings[definition.group][definition.key]
end

--- Sets a value without telling anybody. Returns whether it has changed.
function EconomySettings.apply(definition, value)
    value = SettingDefinitions.sanitize(definition, value)
    if value == nil or value == EconomySettings.getValue(definition) then
        return false
    end
    EconomySettings[definition.group][definition.key] = value
    return true
end

--- The function is called whenever settings have changed, on the server and on clients.
function EconomySettings.addListener(callback)
    table.insert(listeners, callback)
end

function EconomySettings.notifyListeners()
    for _, callback in ipairs(listeners) do
        callback()
    end
end

--- Changes settings and brings them to everybody else. changes is a list of { group, key, value }.
function EconomySettings.change(changes)
    if not FarmAccess.isLocalAdmin() then
        return false
    end
    local definitions = {}
    for _, change in ipairs(changes) do
        local definition = SettingDefinitions.get(change[1], change[2])
        if EconomySettings.apply(definition, change[3]) then
            table.insert(definitions, definition)
        end
    end
    EconomySettings.distribute(definitions)
    return true
end

--- Sends the current values of the settings, the server to all clients, a client to the server.
function EconomySettings.distribute(definitions)
    if #definitions == 0 then
        return
    end
    local event = EconomySettingsEvent.new(definitions)
    if FarmAccess.isServer() then
        g_server:broadcastEvent(event, false)
    else
        g_client:getServerConnection():sendEvent(event)
    end
    EconomySettings.notifyListeners()
end

--- Asks the server for all values, called once the mission is loaded on a client.
function EconomySettings:request()
    g_client:getServerConnection():sendEvent(EconomySettingsRequestEvent.new())
end

function EconomySettings.start()
    EconomySettings.setDefaults()
    if FarmAccess.isServer() then
        SettingsStorage.load()
    else
        g_messageCenter:subscribeOneshot(MessageType.CURRENT_MISSION_LOADED, EconomySettings.request, EconomySettings)
    end
    EconomySettings.registerCommands()
end

function EconomySettings.stop()
    g_messageCenter:unsubscribeAll(EconomySettings)
    listeners = {}
end

local function describeGroup(group)
    local lines = {}
    for _, definition in ipairs(SettingDefinitions.LIST) do
        if group == nil or definition.group == group then
            table.insert(lines, string.format("  %-34s = %s", definition.name, tostring(EconomySettings.getValue(definition))))
        end
    end
    return table.concat(lines, "\n")
end

--- Shows or changes a setting from the console.
function EconomySettings.configure(group, name, value)
    if name == nil or name == "" then
        return describeGroup(group)
    end
    local definition = SettingDefinitions.find(name, group)
    if definition == nil then
        return string.format("Unknown setting '%s'.", name)
    end
    if value ~= nil and value ~= "" then
        if not FarmAccess.isLocalAdmin() then
            return "Only admins can change settings."
        elseif SettingDefinitions.sanitize(definition, value) == nil then
            return string.format("'%s' is not a valid value for %s.", value, definition.name)
        end
        EconomySettings.change({ { definition.group, definition.key, value } })
    end
    return string.format("%s = %s", definition.name, tostring(EconomySettings.getValue(definition)))
end

local function reload()
    if not FarmAccess.isServer() then
        return "Only the server can read the settings again."
    end
    EconomySettings.setDefaults()
    SettingsStorage.load()
    EconomySettings.distribute(SettingDefinitions.LIST)
    return "The settings of the savegame are in use again."
end

function EconomySettings.registerCommands()
    for name, group in pairs({ aoConfig = false, fsConfig = "fleet", roConfig = "repair", hlConfig = "helper" }) do
        ConsoleCommands.add(name, "Shows or changes settings of Farm Economy", function(key, value)
            return EconomySettings.configure(group or nil, key, value)
        end, "[name] [value]")
    end
    for _, name in ipairs({ "aoReload", "fsReloadConfig", "roReloadConfig", "hlReload" }) do
        ConsoleCommands.add(name, "Reads the settings of the savegame again", reload)
    end
end

EconomySettings.setDefaults()
