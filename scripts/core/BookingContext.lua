-- Remembers which vehicle and which helper job cause a payment. The game books money for
-- a farm only, so the functions that pay for a vehicle are wrapped here.

BookingContext = {}

BookingContext.vehicle = nil
BookingContext.job = nil

--- Functions of the vehicle specializations that buy something or pay for a machine.
local VEHICLE_FUNCTIONS = {
    { "Motorized", "updateConsumers" },
    { "SowingMachine", "onEndWorkAreaProcessing" },
    { "Sprayer", "getExternalFill" },
    { "TreePlanter", "onUpdateTick" },
    { "TreePlanter", "createTree" },
    { "PalletFiller", "onCreatePalletFinished" },
    { "Wearable", "repairVehicle" },
}

local function finish(previousVehicle, previousJob, ...)
    BookingContext.vehicle, BookingContext.job = previousVehicle, previousJob
    return ...
end

--- Calls the function while its bookings belong to the vehicle.
function BookingContext.runForVehicle(vehicle, func, ...)
    local previousVehicle, previousJob = BookingContext.vehicle, BookingContext.job
    BookingContext.vehicle = vehicle
    return finish(previousVehicle, previousJob, func(...))
end

--- Calls the function while its bookings belong to the job and its vehicle.
function BookingContext.runForJob(job, func, ...)
    local previousVehicle, previousJob = BookingContext.vehicle, BookingContext.job
    BookingContext.vehicle, BookingContext.job = BookingContext.getJobVehicle(job), job
    return finish(previousVehicle, previousJob, func(...))
end

--- Clears what an aborted function has left behind.
function BookingContext.reset()
    BookingContext.vehicle, BookingContext.job = nil, nil
end

--- Returns the vehicle a helper job drives, or nil.
function BookingContext.getJobVehicle(job)
    local parameter = job ~= nil and job.vehicleParameter or nil
    return parameter ~= nil and parameter:getVehicle() or nil
end

--- Returns the running job that drives this vehicle or the machine it is attached to.
function BookingContext.getActiveJob(vehicle)
    if vehicle == nil then
        return nil
    end
    local rootVehicle = vehicle.rootVehicle or vehicle
    for _, job in ipairs(g_currentMission.aiSystem:getActiveJobs()) do
        local jobVehicle = BookingContext.getJobVehicle(job)
        if jobVehicle ~= nil and (jobVehicle.rootVehicle or jobVehicle) == rootVehicle then
            return job
        end
    end
    return nil
end

--- The vehicle types copy these functions, so this has to happen before they are validated.
function BookingContext.install()
    for _, entry in ipairs(VEHICLE_FUNCTIONS) do
        local class, name = _G[entry[1]], entry[2]
        if class ~= nil and class[name] ~= nil then
            class[name] = Utils.overwrittenFunction(class[name], function(vehicle, superFunc, ...)
                return BookingContext.runForVehicle(vehicle, superFunc, vehicle, ...)
            end)
        else
            Logging.warning("[FarmEconomy] %s.%s is missing, its costs stay without a vehicle.", entry[1], name)
        end
    end

    ConsumableRefillEvent.run = Utils.overwrittenFunction(ConsumableRefillEvent.run, function(event, superFunc, ...)
        return BookingContext.runForVehicle(event.object, superFunc, event, ...)
    end)
    for _, name in ipairs({ "updateCost", "stop" }) do
        AIJob[name] = Utils.overwrittenFunction(AIJob[name], function(job, superFunc, ...)
            return BookingContext.runForJob(job, superFunc, job, ...)
        end)
    end
end

BookingContext.install()
