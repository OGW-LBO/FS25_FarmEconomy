-- Reads everything the fleet export lists about one machine.

FleetExportRow = {}

local TANKS = { diesel = "DIESEL", def = "DEF", electric = "ELECTRICCHARGE", methane = "METHANE" }

--- Average values need some time of work.
local MIN_HOURS = 0.1

local function getUsage(vehicle)
    local rootVehicle = vehicle.rootVehicle
    if rootVehicle.getIsAIActive ~= nil and rootVehicle:getIsAIActive() then
        return "helfer"
    elseif rootVehicle.getIsControlled ~= nil and rootVehicle:getIsControlled() then
        return "spieler"
    end
    return "frei"
end

local function getAttacherId(vehicle)
    local attacherVehicle = vehicle.getAttacherVehicle ~= nil and vehicle:getAttacherVehicle() or nil
    return attacherVehicle ~= nil and attacherVehicle:getUniqueId() or ""
end

local function getBrand(storeItem)
    local brand = storeItem ~= nil and g_brandManager:getBrandByIndex(storeItem.brandIndex) or nil
    return brand ~= nil and brand.title or ""
end

local function addTanks(row, vehicle)
    if vehicle.spec_motorized == nil then
        return
    end
    for key, name in pairs(TANKS) do
        local fillUnitIndex = vehicle:getConsumerFillUnitIndex(FillType[name])
        if fillUnitIndex ~= nil then
            local capacity = vehicle:getFillUnitCapacity(fillUnitIndex)
            row[key] = vehicle:getFillUnitFillLevel(fillUnitIndex)
            row[key .. "Share"] = capacity > 0 and row[key] / capacity * 100 or nil
        end
    end
end

local function addTechnicalData(row, vehicle, storeItem)
    if storeItem ~= nil then
        StoreItemUtil.loadSpecsFromXML(storeItem)
        row.maxSpeed = storeItem.specs.maxSpeed
        if vehicle.spec_motorized ~= nil then
            row.power = tonumber((Motorized.getSpecValuePower(storeItem, vehicle, nil, nil, true)))
        end
    end
    row.mass = vehicle:getTotalMass(true)
    row.dirt = vehicle.getDirtAmount ~= nil and vehicle:getDirtAmount() * 100 or 0
    local x, _, z = getWorldTranslation(vehicle.rootNode)
    row.posX, row.posZ = x, z
end

local function getCosts(vehicle, period)
    local entry = MachineReport.evaluate(vehicle, period)
    if entry ~= nil then
        local hasAverages = period ~= MachineReport.TOTAL and entry.hours >= MIN_HOURS
        entry.litersPerHour = hasAverages and entry.liters > 0 and entry.liters / entry.hours or nil
        entry.haPerHour = hasAverages and entry.area > 0 and entry.area / entry.hours or nil
        entry.period = period
    end
    return entry
end

--- Returns the row of a machine with the costs of every period.
function FleetExportRow.create(vehicle)
    local storeItem = g_storeManager:getItemByXMLFilename(vehicle.configFileName)
    local history = vehicle.repairHistory or { numRepairs = 0, totalCosts = 0 }
    local isLeased = FleetTax.isLeased(vehicle)
    local row = {
        name = vehicle:getFullName(),
        category = storeItem ~= nil and storeItem.categoryName or "",
        file = NetworkUtil.convertToNetworkFilename(vehicle.configFileName),
        id = vehicle:getUniqueId(),
        status = isLeased and FleetExportFields.STATUS_LEASED or FleetExportFields.STATUS_OWNED,
        brand = getBrand(storeItem),
        usage = getUsage(vehicle),
        attachedTo = getAttacherId(vehicle),
        age = vehicle.age,
        hours = vehicle.operatingTime / MachineAccounts.MS_PER_HOUR,
        price = vehicle:getPrice(),
        value = isLeased and 0 or vehicle:getSellPrice(),
        condition = (1 - vehicle:getDamageAmount()) * 100,
        wear = vehicle:getWearTotalAmount() * 100,
        numRepairs = history.numRepairs,
        repairCosts = history.totalCosts,
        costs = {},
    }
    addTanks(row, vehicle)
    addTechnicalData(row, vehicle, storeItem)
    if MachineAccounts.isRecording() then
        for period in ipairs(MachineReport.PERIOD_IDS) do
            table.insert(row.costs, getCosts(vehicle, period))
        end
    end
    return row
end
