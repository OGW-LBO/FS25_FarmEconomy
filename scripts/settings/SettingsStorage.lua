-- Keeps the settings in the folder of the savegame. Savegames from before version 2 take
-- over the settings file that used to apply to all savegames.

SettingsStorage = {}

local FILENAME = "FS25_FarmEconomy_Settings.xml"
local ROOT = "farmEconomySettings"
local LEGACY_FILENAME = "settings.xml"
local LEGACY_ROOT = "settings"

--- Grace periods above this were counted in days.
local MAX_GRACE_MONTHS = 24
local DEFAULT_GRACE_MONTHS = 3

local settingsDirectory = g_currentModSettingsDirectory

local function getPath(definition)
    return string.format("%s.%s#%s", ROOT, definition.group, definition.key)
end

local function readAll(xmlFile, getValuePath)
    for _, definition in ipairs(SettingDefinitions.LIST) do
        local path = getValuePath(definition)
        local value
        if definition.isBoolean then
            value = xmlFile:getBool(path)
        else
            value = xmlFile:getFloat(path)
        end
        if value ~= nil then
            EconomySettings.apply(definition, value)
        end
    end
end

--- Early versions had other names for the grace period and for the costs of productions.
local function importOldNames(xmlFile)
    local days = xmlFile:getFloat(LEGACY_ROOT .. ".ao.karenzTage")
    if days ~= nil and xmlFile:getFloat(LEGACY_ROOT .. ".ao.karenzMonate") == nil then
        EconomySettings.apply(SettingDefinitions.get("economy", "graceMonths"), days > MAX_GRACE_MONTHS and DEFAULT_GRACE_MONTHS or days)
    end
    local scalesCosts = xmlFile:getBool(LEGACY_ROOT .. ".ao.prodKostenMit")
    if scalesCosts ~= nil and xmlFile:getFloat(LEGACY_ROOT .. ".ao.prodKosten") == nil then
        EconomySettings.apply(SettingDefinitions.get("economy", "productionCostMode"), scalesCosts and 2 or 0)
    end
end

--- Takes over the old file. It stays as it is, other savegames may still need it.
local function importLegacy()
    local xmlFile = XMLFile.loadIfExists("farmEconomyLegacySettings", settingsDirectory .. LEGACY_FILENAME)
    if xmlFile == nil then
        return
    end
    readAll(xmlFile, function(definition)
        return LEGACY_ROOT .. "." .. definition.legacyPath
    end)
    importOldNames(xmlFile)
    xmlFile:delete()
    Logging.info("[FarmEconomy] The settings of the previous version now belong to this savegame.")
end

function SettingsStorage.load()
    local xmlFile = SavegameStore.open(FILENAME)
    if xmlFile == nil then
        importLegacy()
        return
    end
    readAll(xmlFile, getPath)
    xmlFile:delete()
end

function SettingsStorage.save()
    SavegameStore.write(FILENAME, ROOT, function(xmlFile)
        for _, definition in ipairs(SettingDefinitions.LIST) do
            local value = EconomySettings.getValue(definition)
            if definition.isBoolean then
                xmlFile:setBool(getPath(definition), value)
            else
                xmlFile:setFloat(getPath(definition), value)
            end
        end
    end)
end
