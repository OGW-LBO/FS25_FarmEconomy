-- Files of the mod in the folder of the savegame.

SavegameStore = {}

--- Returns the folder of the savegame, or nil as long as it was never saved.
function SavegameStore.getDirectory()
    return g_currentMission.missionInfo.savegameDirectory
end

--- Files written between two saves need a folder that already holds a savegame.
function SavegameStore.isWritable()
    local directory = SavegameStore.getDirectory()
    return directory ~= nil and fileExists(directory .. "/farms.xml")
end

function SavegameStore.getPath(filename)
    local directory = SavegameStore.getDirectory()
    return directory ~= nil and directory .. "/" .. filename or nil
end

--- Opens an XML file of the savegame, returns nil when there is none.
function SavegameStore.open(filename)
    local path = SavegameStore.getPath(filename)
    return path ~= nil and XMLFile.loadIfExists("farmEconomyXML", path) or nil
end

--- Creates an XML file, lets the function fill it and saves it.
function SavegameStore.write(filename, rootName, fill)
    local path = SavegameStore.getPath(filename)
    local xmlFile = path ~= nil and XMLFile.create("farmEconomyXML", path, rootName) or nil
    if xmlFile == nil then
        Logging.warning("[FarmEconomy] %s could not be written.", filename)
        return false
    end
    fill(xmlFile)
    xmlFile:save()
    xmlFile:delete()
    return true
end

--- Writes a text file. Returns false when the game does not allow it.
function SavegameStore.writeText(path, text)
    local file = io.open(path, "w")
    if file == nil then
        return false
    end
    file:write(text)
    file:close()
    return true
end

FSCareerMissionInfo.saveToXMLFile = Utils.appendedFunction(FSCareerMissionInfo.saveToXMLFile, function()
    FarmEconomy.onSave()
end)
