-- Answers who is asking and which farm the numbers belong to.

FarmAccess = {}

local TRAFFIC_MODS = { "FS25_LivingRoads", "FS25_NachbarFelder" }

function FarmAccess.isServer()
    return g_currentMission ~= nil and g_currentMission:getIsServer()
end

--- A dedicated server has no player, no display and no sound.
function FarmAccess.hasDisplay()
    return g_dedicatedServer == nil and g_currentMission ~= nil and g_currentMission:getIsClient()
end

--- Returns the farm of the local player, or nil for spectators and dedicated servers.
function FarmAccess.getLocalFarmId()
    if not FarmAccess.hasDisplay() then
        return nil
    end
    local farmId = g_currentMission:getFarmId()
    if farmId == nil or farmId == FarmManager.SPECTATOR_FARM_ID then
        return nil
    end
    return farmId
end

function FarmAccess.getFarm(farmId)
    if farmId == nil or farmId == FarmManager.SPECTATOR_FARM_ID then
        return nil
    end
    return g_farmManager:getFarmById(farmId)
end

--- Returns the farm that belongs to the traffic of another mod, or nil.
local function getTrafficFarmId()
    for _, modName in ipairs(TRAFFIC_MODS) do
        local environment = ModEnvironment.get(modName)
        local manager = environment ~= nil and environment.g_NachbarFelderManager or nil
        if manager ~= nil then
            return manager.farmId
        end
    end
    return nil
end

local function hasMembers(farm)
    for _, name in ipairs({ "players", "activeUsers", "userIdToPlayer" }) do
        local members = farm[name]
        if type(members) == "table" and next(members) ~= nil then
            return true
        end
    end
    return false
end

--- Farms without any member, spectators and traffic are not part of the economy.
function FarmAccess.isPlayerFarm(farmId)
    local farm = FarmAccess.getFarm(farmId)
    return farm ~= nil and farmId ~= getTrafficFarmId() and hasMembers(farm)
end

--- Returns the ids of all farms of players, sorted.
function FarmAccess.getPlayerFarmIds()
    local farmIds = {}
    for _, farm in pairs(g_farmManager:getFarms()) do
        if FarmAccess.isPlayerFarm(farm.farmId) then
            table.insert(farmIds, farm.farmId)
        end
    end
    table.sort(farmIds)
    return farmIds
end

function FarmAccess.getBalance(farmId)
    local farm = FarmAccess.getFarm(farmId)
    return farm ~= nil and farm.money or 0
end

function FarmAccess.getLoan(farmId)
    local farm = FarmAccess.getFarm(farmId)
    return farm ~= nil and farm.loan or 0
end

function FarmAccess.getFarmName(farmId)
    local farm = FarmAccess.getFarm(farmId)
    if farm ~= nil and farm.name ~= nil and farm.name ~= "" then
        return farm.name
    end
    return Formatter.format("ao_fp_hofNr", farmId)
end

--- Returns the farm in a single player savegame. There every old booking belongs to it.
function FarmAccess.getSingleplayerFarmId()
    if g_currentMission.missionDynamicInfo.isMultiplayer then
        return nil
    end
    return FarmManager.SINGLEPLAYER_FARM_ID
end

--- Only the server knows the rights of a connection.
function FarmAccess.isAdmin(connection)
    local user = g_currentMission.userManager:getUserByConnection(connection)
    return user ~= nil and user:getIsMasterUser()
end

function FarmAccess.isLocalAdmin()
    return FarmAccess.isServer() or g_currentMission.isMasterUser == true
end

function FarmAccess.getFarmIdByConnection(connection)
    local userId = g_currentMission.userManager:getUserIdByConnection(connection)
    local farm = userId ~= nil and g_farmManager:getFarmByUserId(userId) or nil
    if farm == nil or farm.farmId == FarmManager.SPECTATOR_FARM_ID then
        return nil
    end
    return farm.farmId
end

--- Players see their own farm, admins may look at every farm.
function FarmAccess.canView(connection, farmId)
    if FarmAccess.getFarm(farmId) == nil then
        return false
    end
    return farmId == FarmAccess.getFarmIdByConnection(connection) or FarmAccess.isAdmin(connection)
end

--- Calls the function with the connection of every player of the farm on another computer.
-- farmId nil means all farms.
function FarmAccess.forEachConnection(farmId, callback)
    for _, player in pairs(g_currentMission.playerSystem.players) do
        local connection = player.connection
        if connection ~= nil and not connection:getIsLocal() and (farmId == nil or player.farmId == farmId) then
            callback(connection)
        end
    end
end
