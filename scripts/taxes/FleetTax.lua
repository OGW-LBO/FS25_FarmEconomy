-- Computes tax and upkeep of the machines. Works the same on the server and on clients.

FleetTax = {}

FleetTax.BILLING_YEARLY = 1

--- Operating time since the last bill that counts as work.
local WORKED_MS = 60000

function FleetTax.isLeased(vehicle)
    return vehicle.propertyState == VehiclePropertyState.LEASED
end

--- Machines and implements owned by a farm, without pallets and borrowed machines.
function FleetTax.isFarmMachine(vehicle)
    return (vehicle.spec_motorized ~= nil or vehicle.spec_attachable ~= nil) and vehicle.spec_pallet == nil
        and vehicle.propertyState ~= VehiclePropertyState.MISSION
        and FarmAccess.getFarm(vehicle:getOwnerFarmId()) ~= nil
end

function FleetTax.isTaxable(vehicle)
    if not FleetTax.isFarmMachine(vehicle) then
        return false
    elseif EconomySettings.fleet.ownedOnly and FleetTax.isLeased(vehicle) then
        return false
    end
    return vehicle.age >= EconomySettings.economy.graceMonths
end

function FleetTax.getValue(vehicle)
    local value = EconomySettings.fleet.useResaleValue and vehicle:getSellPrice() or 0
    return value > 0 and value or vehicle:getPrice()
end

--- Machines without a bill so far count as used.
function FleetTax.hasWorked(vehicle)
    local billedTime = FleetTaxInfo.getBilledTime(vehicle)
    return billedTime == nil or vehicle.operatingTime - billedTime > WORKED_MS
end

function FleetTax.isSheltered(vehicle)
    if vehicle.rootNode == nil or g_currentMission.indoorMask == nil then
        return false
    end
    local x, _, z = getWorldTranslation(vehicle.rootNode)
    return g_currentMission.indoorMask:getIsIndoorAtWorldPosition(x, z)
end

--- Returns the costs of one month and whether the machine was idle and under a roof.
function FleetTax.getMonthlyCosts(vehicle)
    local settings = EconomySettings.fleet
    local isIdle = not FleetTax.hasWorked(vehicle)
    local isSheltered = FleetTax.isSheltered(vehicle)
    local share = 1
    if isIdle then
        share = share * (1 - settings.discountIdle)
    end
    if isSheltered then
        share = share * (1 - settings.discountSheltered)
    end
    share = math.max(share, settings.discountMinShare)

    local perYear = FleetTax.getValue(vehicle) * (settings.taxRatePerYear + settings.upkeepRatePerYear)
    local perMonth = math.max(perYear / GameClock.MONTHS_PER_YEAR * share, settings.minCostPerVehicleMonth)
    return perMonth, isIdle, isSheltered
end

--- Returns the bills of all farms by farm id, each with sum, numVehicles, numIdle, numSheltered and items.
function FleetTax.calculate(numMonths, onlyFarmId)
    local bills = {}
    for _, vehicle in ipairs(g_currentMission.vehicleSystem.vehicles) do
        local farmId = vehicle:getOwnerFarmId()
        if (onlyFarmId == nil or farmId == onlyFarmId) and FleetTax.isTaxable(vehicle) then
            local perMonth, isIdle, isSheltered = FleetTax.getMonthlyCosts(vehicle)
            local bill = bills[farmId]
            if bill == nil then
                bill = { sum = 0, numVehicles = 0, numIdle = 0, numSheltered = 0, items = {} }
                bills[farmId] = bill
            end
            bill.sum = bill.sum + perMonth * numMonths
            bill.numVehicles = bill.numVehicles + 1
            bill.numIdle = bill.numIdle + (isIdle and 1 or 0)
            bill.numSheltered = bill.numSheltered + (isSheltered and 1 or 0)
            table.insert(bill.items, { vehicle = vehicle, amount = perMonth * numMonths })
        end
    end
    return bills
end
