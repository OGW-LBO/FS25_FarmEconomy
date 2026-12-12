-- Adds the specializations of the mod to all vehicle types that can use them.

VehicleTypes = {}

local modName = g_currentModName

--- Names of the specializations in modDesc.xml. They are part of the savegame.
local SPECIALIZATIONS = { "fuhrparkSteuerInfo", "reparaturOekonomie" }
local SPECIALIZATION_MACHINES = "aoMaschinen"

local function addSpecialization(typeManager, typeName, typeEntry, name)
    local fullName = modName .. "." .. name
    if typeEntry.specializationsByName[fullName] == nil then
        typeManager:addSpecialization(typeName, fullName)
    end
end

function VehicleTypes.extend(typeManager)
    if typeManager.typeName ~= "vehicle" then
        return
    end
    for typeName, typeEntry in pairs(typeManager:getTypes()) do
        local specializations = typeEntry.specializationsByName
        if specializations.wearable ~= nil then
            for _, name in ipairs(SPECIALIZATIONS) do
                addSpecialization(typeManager, typeName, typeEntry, name)
            end
            if specializations.motorized ~= nil or specializations.attachable ~= nil then
                addSpecialization(typeManager, typeName, typeEntry, SPECIALIZATION_MACHINES)
            end
        end
    end
end

TypeManager.validateTypes = Utils.prependedFunction(TypeManager.validateTypes, VehicleTypes.extend)
