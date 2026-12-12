-- Columns of the fleet export. The attributes are read by other programs, so new ones are
-- only added. Entries: key, attribute, digits behind the comma, whether it may be unknown.

FleetExportFields = {}

local function createFields(entries)
    local fields = {}
    for i, entry in ipairs(entries) do
        fields[i] = { key = entry[1], attribute = entry[2], digits = entry[3], isOptional = entry[4] == true }
    end
    return fields
end

FleetExportFields.TEXTS = createFields({
    { "name", "name" },
    { "category", "kategorie" },
    { "file", "datei" },
    { "id", "id" },
    { "status", "status" },
    { "brand", "marke" },
    { "usage", "nutzung" },
    { "attachedTo", "angehaengtAn" },
})

FleetExportFields.NUMBERS = createFields({
    { "age", "alterMonate", 0 },
    { "hours", "betriebsstunden", 1 },
    { "price", "kaufpreis", 0 },
    { "value", "zeitwert", 0 },
    { "condition", "zustand", 0 },
    { "wear", "lackschaden", 0 },
    { "numRepairs", "reparaturen", 0 },
    { "repairCosts", "reparaturKosten", 0 },
    { "power", "leistungPS", 0, true },
    { "maxSpeed", "hoechstKmh", 0, true },
    { "mass", "gewichtT", 2, true },
    { "dirt", "verschmutzung", 0 },
    { "diesel", "diesel", 1, true },
    { "dieselShare", "dieselProzent", 0, true },
    { "def", "adblue", 1, true },
    { "defShare", "adblueProzent", 0, true },
    { "electric", "strom", 1, true },
    { "electricShare", "stromProzent", 0, true },
    { "methane", "methan", 1, true },
    { "methaneShare", "methanProzent", 0, true },
    { "posX", "posX", 1 },
    { "posZ", "posZ", 1 },
})

--- Costs of a period, the keys are those of an entry of the machine report.
FleetExportFields.COSTS = createFields({
    { "hours", "betriebsstunden", 1 },
    { "days", "tage", 0 },
    { "depreciation", "wertverlust", 0 },
    { "repair", "reparatur", 0 },
    { "fuelCosts", "kraftstoff", 0 },
    { "liters", "liter", 0 },
    { "fleetTax", "fuhrparkKosten", 0 },
    { "leasing", "leasing", 0 },
    { "sum", "summe", 0 },
    { "area", "hektar", 2 },
    { "costsPerHour", "jeStunde", 2, true },
    { "costsPerHa", "jeHektar", 2, true },
    { "litersPerHour", "literJeStunde", 1, true },
    { "haPerHour", "hektarJeStunde", 2, true },
    { "wages", "helferlohn", 0 },
    { "supplies", "betriebsmittel", 0 },
})

FleetExportFields.STATUS_OWNED = "eigen"
FleetExportFields.STATUS_LEASED = "geleast"
