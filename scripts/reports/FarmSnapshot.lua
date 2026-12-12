-- What a farm owns at this moment.

FarmSnapshot = {}

--- Values in the order of the report, with the name of their attribute in the savegame.
FarmSnapshot.VALUES = {
    { key = "netWorth", attribute = "vermoegen" },
    { key = "money", attribute = "geld" },
    { key = "loan", attribute = "kredit" },
    { key = "vehicles", attribute = "fahrzeuge" },
    { key = "buildings", attribute = "gebaeude" },
    { key = "land", attribute = "land" },
    { key = "landHa", attribute = "landHa" },
    { key = "fieldHa", attribute = "feldHa" },
    { key = "numVehicles", attribute = "anzahlFahrzeuge" },
}

local function getVehicles(farmId)
    local value, count = 0, 0
    for _, vehicle in ipairs(g_currentMission.vehicleSystem.vehicles) do
        if vehicle:getOwnerFarmId() == farmId and vehicle.propertyState == VehiclePropertyState.OWNED
                and FleetTax.isFarmMachine(vehicle) then
            value = value + vehicle:getSellPrice()
            count = count + 1
        end
    end
    return value, count
end

local function getBuildings(farmId)
    local value = 0
    for _, placeable in ipairs(g_currentMission.placeableSystem.placeables) do
        if placeable:getOwnerFarmId() == farmId then
            value = value + (placeable:getSellPrice() or 0)
        end
    end
    return value
end

--- Returns the field area of a farm in hectares.
function FarmSnapshot.getFieldHectares(farmId)
    local hectares = 0
    for _, field in pairs(g_fieldManager:getFields()) do
        if field.farmland ~= nil and g_farmlandManager:getFarmlandOwner(field.farmland.id) == farmId then
            hectares = hectares + (field.areaHa or 0)
        end
    end
    return hectares
end

function FarmSnapshot.create(farmId)
    local snapshot = {
        money = FarmAccess.getBalance(farmId),
        loan = FarmAccess.getLoan(farmId),
        buildings = getBuildings(farmId),
        fieldHa = FarmSnapshot.getFieldHectares(farmId),
    }
    snapshot.vehicles, snapshot.numVehicles = getVehicles(farmId)
    local land, _, landHa = PropertyTax.getLand(farmId)
    snapshot.land, snapshot.landHa = land, landHa
    snapshot.netWorth = snapshot.money - snapshot.loan + snapshot.vehicles + snapshot.buildings + snapshot.land
    return snapshot
end
