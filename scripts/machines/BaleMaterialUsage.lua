-- Scales how much twine, net and wrap a bale needs. The values of the game are far below
-- those of a real farm.

BaleMaterialUsage = {}

local function isAffected(vehicle)
    if not EconomySettings.economy.usageOnlyOwned then
        return true
    end
    return vehicle.propertyState ~= VehiclePropertyState.MISSION and vehicle.propertyState ~= VehiclePropertyState.LEASED
end

--- Keeps the value of the game next to the changed one, so the factor can change at any time.
local function scale(baleType, key, factor)
    local originalKey = key .. "Original"
    local original = baleType[originalKey] or baleType[key]
    if original ~= nil and original > 0 then
        baleType[originalKey] = original
        baleType[key] = original * factor
    end
end

local function applyToBaler(vehicle)
    local settings = EconomySettings.economy
    for _, baleType in ipairs(vehicle.spec_baler.baleTypes or {}) do
        local factor = baleType.isRoundBale and settings.usageNet or settings.usageTwine
        scale(baleType, "consumableUsage", isAffected(vehicle) and factor or 1)
    end
end

local function applyToWrapper(vehicle)
    local spec = vehicle.spec_baleWrapper
    local factor = isAffected(vehicle) and EconomySettings.economy.usageWrap or 1
    for _, wrapper in pairs({ spec.roundBaleWrapper, spec.squareBaleWrapper }) do
        for _, baleType in ipairs(wrapper.allowedBaleTypes or {}) do
            scale(baleType, "wrapUsage", factor)
        end
    end
end

--- Applies the settings to all balers and wrappers of the savegame.
function BaleMaterialUsage.applyToAll()
    for _, vehicle in ipairs(g_currentMission.vehicleSystem.vehicles) do
        if vehicle.spec_baler ~= nil then
            applyToBaler(vehicle)
        end
        if vehicle.spec_baleWrapper ~= nil then
            applyToWrapper(vehicle)
        end
    end
end

function BaleMaterialUsage.start()
    EconomySettings.addListener(BaleMaterialUsage.applyToAll)
end

Baler.onPostLoad = Utils.appendedFunction(Baler.onPostLoad, applyToBaler)
BaleWrapper.onPostLoad = Utils.appendedFunction(BaleWrapper.onPostLoad, applyToWrapper)
