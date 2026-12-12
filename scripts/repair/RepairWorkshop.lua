-- Tells the player in the workshop when a machine is no longer worth its repairs.

RepairWorkshop = {}

local warnedVehicle = nil

local function onSetVehicle(screen, vehicle)
    if vehicle == nil or vehicle.repairHistory == nil or vehicle == warnedVehicle then
        return
    end
    warnedVehicle = vehicle
    local share, level = RepairEconomics.getRating(vehicle)
    if level == RepairEconomics.LEVEL_UNECONOMIC then
        InfoDialog.show(Formatter.format("ro_werkstatt_kritisch", vehicle:getFullName(), Formatter.percent(share, 0)))
    end
end

function RepairWorkshop.reset()
    warnedVehicle = nil
end

WorkshopScreen.setVehicle = Utils.appendedFunction(WorkshopScreen.setVehicle, onSetVehicle)
