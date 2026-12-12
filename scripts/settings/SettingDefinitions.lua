-- Every setting with its default, its limits and the name it had before version 2.

SettingDefinitions = {}

--- The order of the groups and of their settings is the one in the network stream.
-- Entries: key, name before version 2, default, smallest and largest value.
SettingDefinitions.GROUPS = {
    { id = "economy", legacyId = "ao", settings = {
        { "pricesEnabled", "preiseAktiv", true },
        { "priceCrops", "preisFruechte", 0.75, 0.10, 1.50 },
        { "priceProducts", "preisProdukte", 0.75, 0.10, 1.50 },
        { "propertyTaxEnabled", "grundsteuerAktiv", false },
        { "propertyTaxPerYear", "grundsteuerProJahr", 0.02, 0, 0.20 },
        { "brakeEnabled", "bremseAktiv", true },
        { "brakeShare", "bremseAnteil", 0.25, 0.05, 1 },
        { "brakeWindow", "bremseFenster", 5, 1, 30 },
        { "brakeCushion", "bremsePolster", 2, 0, 3 },
        { "minBalance", "notbremseKonto", 50000, 0, 5000000 },
        { "graceMonths", "karenzMonate", 3, 0, 24 },
        { "usageOnlyOwned", "verbrauchNurEigene", true },
        { "usageTwine", "verbrauchBindegarn", 5, 0, 100 },
        { "usageNet", "verbrauchNetz", 5, 0, 100 },
        { "usageWrap", "verbrauchFolie", 3, 0, 100 },
        { "fuelEnabled", "dieselAktiv", false },
        { "fuelFactor", "dieselFaktor", 1, 0.10, 4 },
        { "fuelFactorRoad", "dieselFaktorFahrt", 1, 0.10, 4 },
        { "fuelPerKwh", "dieselProKwh", 0, 0, 0.60 },
        { "fuelLoadCurve", "dieselLastkurve", false },
        { "fuelDisplay", "dieselAnzeige", true },
        { "interestEnabled", "zinsAktiv", false },
        { "interestRate", "zinsSatz", 0.02, 0, 0.10 },
        { "interestLimit1", "zinsGrenze1", 500000, 0, 50000000 },
        { "interestLimit2", "zinsGrenze2", 2000000, 0, 50000000 },
        { "productionEnabled", "prodAktiv", false },
        { "productionFactor", "prodFaktor", 1, 0.25, 10 },
        { "productionCostMode", "prodKosten", 2, 0, 2 },
        { "cashBookEnabled", "buchAktiv", true },
        { "cashBookThreshold", "buchSchwelle", 50, 0, 5000 },
        { "machineAccountsEnabled", "mkAktiv", true },
        { "fleetExport", "fpExport", 0, 0, 4 },
        { "notifications", "meldungen", true },
        { "autoEnabled", "autoAktiv", true },
        { "autoLevel", "autoStufe", 1, 0, 4 },
        { "autoTargetMin", "autoZielMin", 2000, 0, 20000 },
        { "autoTargetMax", "autoZielMax", 2700, 0, 20000 },
        { "autoStep", "autoSchritt", 0.05, 0.01, 0.50 },
    } },
    { id = "fleet", legacyId = "fuhrpark", settings = {
        { "enabled", "enabled", true },
        { "billingMode", "billingMode", 0, 0, 1 },
        { "taxRatePerYear", "taxRatePerYear", 0.02, 0, 0.50 },
        { "upkeepRatePerYear", "upkeepRatePerYear", 0.03, 0, 0.50 },
        { "useResaleValue", "useResaleValue", true },
        { "discountIdle", "rabattRuhend", 0.50, 0, 1 },
        { "discountSheltered", "rabattUnterstand", 0.30, 0, 1 },
        { "discountMinShare", "rabattMinAnteil", 0.20, 0, 1 },
        { "minCostPerVehicleMonth", "minCostPerVehicleMonth", 5, 0, 10000 },
        { "ownedOnly", "ownedOnly", true },
        { "showNotification", "showNotification", true },
        { "showInInfoBox", "showInInfoBox", true },
    } },
    { id = "repair", legacyId = "reparatur", settings = {
        { "baseFactorRepair", "grundfaktorReparatur", 1.1, 0.5, 3 },
        { "factorHours", "faktorStunden", 0.6, 0, 1.5 },
        { "referenceHours", "referenzStunden", 100, 25, 300 },
        { "factorPerRepair", "faktorProReparatur", 0.02, 0, 0.10 },
        { "factorAge", "faktorAlter", 0, 0, 1 },
        { "factorMax", "faktorMax", 1.8, 1.5, 4 },
        { "baseFactorRepaint", "grundfaktorLackieren", 1, 0.5, 3 },
        { "damageSpeed", "tempoSchaden", 1, 0.25, 3 },
        { "paintWearSpeed", "tempoLack", 1, 0.25, 3 },
        { "warnShare", "warnAnteil", 0.25, 0.10, 0.90 },
        { "criticalShare", "kritischAnteil", 0.45, 0.15, 1.20 },
        { "rateByResaleValue", "bewertungNachRestwert", true },
        { "replacementMinNewPrice", "neukaufMindestNeupreis", 0.25, 0, 1 },
        { "warnHours", "warnStunden", 80, 0, 1000 },
        { "criticalHours", "kritischStunden", 120, 0, 1000 },
        { "classesEnabled", "klassenAktiv", true },
        { "classWearHarvester", "klasseTempoErnte", 1.25, 0.1, 3 },
        { "classWearMotor", "klasseTempoMotor", 1, 0.1, 3 },
        { "classWearTool", "klasseTempoAnbau", 0.75, 0.1, 3 },
        { "classReplacementHarvester", "klasseNeukaufErnte", 0.85, 0.1, 5 },
        { "classReplacementMotor", "klasseNeukaufMotor", 1, 0.1, 5 },
        { "classReplacementTool", "klasseNeukaufAnbau", 2, 0.1, 5 },
        { "displayHoursFactor", "anzeigeStundenFaktor", 1, 0.1, 100 },
    } },
    { id = "helper", legacyId = "helfer", settings = {
        { "isActive", "aktiv", true },
        { "paymentMode", "bezahlModus", 0, 0, 1 },
        { "difficultyLevel", "schwierigkeit", 0, 0, 4 },
        { "wageLevel", "lohnStufe", 1, 0, 3 },
        { "factorApprentice", "faktorAzubi", 0.6, 0, 5 },
        { "factorUnskilled", "faktorQuer", 1, 0, 5 },
        { "factorSkilled", "faktorAusgelernt", 1.6, 0, 5 },
        { "factorCustom", "faktorEigen", 1, 0, 5 },
        { "fixedWage", "festLohn", 500, 0, 1000000 },
        { "randomAvailability", "zufallVerfuegbar", true },
        { "marketMin", "marktMin", 0.4, 0, 3 },
        { "marketMax", "marktMax", 1.3, 0, 3 },
        { "fixedMarketBase", "festMarktBasis", 400, 0, 1000000 },
        { "priceLight", "preisLeicht", 200, 0, 1000000 },
        { "priceMedium", "preisMittel", 350, 0, 1000000 },
        { "priceGround", "preisBoden", 450, 0, 1000000 },
        { "priceBale", "preisPressen", 350, 0, 1000000 },
        { "priceHarvest", "preisDreschen", 650, 0, 1000000 },
        { "priceChop", "preisHaeckseln", 750, 0, 1000000 },
        { "notification", "meldung", true },
        { "freeSupplies", "gratisBetrieb", true },
        { "onlyOnSuccess", "nurBeiErfolg", true },
    } },
}

--- Settings that choose an entry of a list or count something.
local WHOLE_NUMBERS = {
    brakeWindow = true, brakeCushion = true, graceMonths = true, productionCostMode = true, fleetExport = true,
    autoLevel = true, billingMode = true, paymentMode = true, difficultyLevel = true, wageLevel = true,
}

--- All settings in one list, with the fields group, key, legacyPath, default, min and max.
SettingDefinitions.LIST = {}

local byName = {}

for _, group in ipairs(SettingDefinitions.GROUPS) do
    for _, entry in ipairs(group.settings) do
        local key, legacyKey, default, min, max = unpack(entry)
        local definition = {
            index = #SettingDefinitions.LIST + 1,
            group = group.id,
            key = key,
            name = group.id .. "." .. key,
            legacyKey = legacyKey,
            legacyPath = group.legacyId .. "." .. legacyKey,
            default = default,
            isBoolean = type(default) == "boolean",
            isWhole = WHOLE_NUMBERS[key] == true,
            min = min,
            max = max,
        }
        table.insert(SettingDefinitions.LIST, definition)
        byName[definition.name] = definition
        byName[definition.legacyPath] = definition
    end
end

function SettingDefinitions.get(group, key)
    return byName[group .. "." .. key]
end

--- Finds a setting by "key" or "group.key", the names from before version 2 work as well.
function SettingDefinitions.find(name, group)
    if byName[name] ~= nil then
        return byName[name]
    end
    for _, definition in ipairs(SettingDefinitions.LIST) do
        if (definition.key == name or definition.legacyKey == name) and (group == nil or definition.group == group) then
            return definition
        end
    end
    return nil
end

--- Returns the value within the limits, or nil when it does not fit the setting.
function SettingDefinitions.sanitize(definition, value)
    if definition.isBoolean then
        if type(value) == "boolean" then
            return value
        end
        return ConsoleCommands.toBoolean(value)
    end
    value = tonumber(value)
    if value == nil or value ~= value then
        return nil
    end
    value = math.min(math.max(value, definition.min), definition.max)
    if definition.isWhole then
        return math.floor(value + 0.5)
    end
    return math.floor(value * 10000 + 0.5) / 10000
end
