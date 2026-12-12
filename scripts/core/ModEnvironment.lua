-- Finds the global tables of other mods.

ModEnvironment = {}

--- Returns the environment of an active mod, or nil.
function ModEnvironment.get(modName)
    local environment = getfenv(0)[modName] or _G[modName]
    return type(environment) == "table" and environment or nil
end
