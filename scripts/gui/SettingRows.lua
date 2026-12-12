-- The rows of the settings page with their choices.

SettingRows = {}

local KIND_SWITCH = "switch"
local KIND_LIST = "list"
local KIND_FACTOR = "factor"
local KIND_PERCENT = "percent"
local KIND_MONEY = "money"
local KIND_MONTHS = "months"
local KIND_FUEL = "fuel"

--- Sections with title and rows. A row has the group and the key of the setting, the key of its
--- text and the kind. Numbers also have the smallest value, the largest one and the step.
SettingRows.SECTIONS = {
    { title = "ao_sec_automatik", hasStatus = true, rows = {
        { "economy", "autoEnabled", "ao_ui_autoAktiv", KIND_SWITCH },
        { "economy", "autoLevel", "ao_ui_autoStufe", KIND_LIST,
            texts = { "ao_opt_leicht", "ao_opt_normal", "ao_opt_schwer", "ao_opt_realistisch", "ao_opt_eigene" } },
        { "economy", "autoTargetMin", "ao_ui_autoZielMin", KIND_MONEY, 500, 6000, 100, unit = "ao_unit_proHa" },
        { "economy", "autoTargetMax", "ao_ui_autoZielMax", KIND_MONEY, 500, 6000, 100, unit = "ao_unit_proHa" },
    } },
    { title = "ao_sec_preise", rows = {
        { "economy", "pricesEnabled", "ao_ui_preiseAktiv", KIND_SWITCH },
        { "economy", "priceCrops", "ao_ui_preisFruechte", KIND_FACTOR, 0.30, 1.20, 0.05 },
        { "economy", "priceProducts", "ao_ui_preisProdukte", KIND_FACTOR, 0.30, 1.20, 0.05 },
    } },
    { title = "ao_sec_bremse", rows = {
        { "economy", "brakeEnabled", "ao_ui_bremseAktiv", KIND_SWITCH },
        { "economy", "brakeShare", "ao_ui_bremseAnteil", KIND_PERCENT, 0.05, 1, 0.05 },
        { "economy", "brakeCushion", "ao_ui_bremsePolster", KIND_LIST,
            texts = { "ao_opt_polsterNie", "ao_opt_polster10", "ao_opt_polster20", "ao_opt_polster50" } },
        { "economy", "minBalance", "ao_ui_notbremseKonto", KIND_MONEY, 0, 500000, 25000 },
        { "economy", "graceMonths", "ao_ui_karenzMonate", KIND_MONTHS, 0, 24, 1 },
    } },
    { title = "ao_sec_fuhrpark", rows = {
        { "fleet", "enabled", "ao_ui_fsEnabled", KIND_SWITCH },
        { "fleet", "taxRatePerYear", "ao_ui_fsTax", KIND_PERCENT, 0, 0.20, 0.005 },
        { "fleet", "upkeepRatePerYear", "ao_ui_fsUpkeep", KIND_PERCENT, 0, 0.30, 0.005 },
        { "fleet", "ownedOnly", "ao_ui_fsOwned", KIND_SWITCH },
        { "fleet", "discountIdle", "ao_ui_fsRuhend", KIND_PERCENT, 0, 1, 0.05 },
        { "fleet", "discountSheltered", "ao_ui_fsDach", KIND_PERCENT, 0, 1, 0.05 },
        { "fleet", "discountMinShare", "ao_ui_fsRabattMin", KIND_PERCENT, 0, 1, 0.05 },
        { "fleet", "billingMode", "ao_ui_fsBilling", KIND_LIST, texts = { "ao_opt_monatlich", "ao_opt_jaehrlich" } },
    } },
    { title = "ao_sec_grundsteuer", rows = {
        { "economy", "propertyTaxEnabled", "ao_ui_gsAktiv", KIND_SWITCH },
        { "economy", "propertyTaxPerYear", "ao_ui_gsSatz", KIND_PERCENT, 0, 0.10, 0.005 },
    } },
    { title = "ao_sec_zins", rows = {
        { "economy", "interestEnabled", "ao_ui_zinsAktiv", KIND_SWITCH },
        { "economy", "interestRate", "ao_ui_zinsSatz", KIND_PERCENT, 0, 0.10, 0.0025, digits = 2 },
        { "economy", "interestLimit1", "ao_ui_zinsGrenze1", KIND_MONEY, 0, 5000000, 50000 },
        { "economy", "interestLimit2", "ao_ui_zinsGrenze2", KIND_MONEY, 0, 10000000, 250000 },
    } },
    { title = "ao_sec_reparatur", rows = {
        { "repair", "baseFactorRepair", "ao_ui_roGrund", KIND_FACTOR, 0.5, 3, 0.1 },
        { "repair", "factorHours", "ao_ui_roStunden", KIND_FACTOR, 0, 1.5, 0.1 },
        { "repair", "factorMax", "ao_ui_roMax", KIND_FACTOR, 1.5, 4, 0.1 },
        { "repair", "damageSpeed", "ao_ui_roTempo", KIND_FACTOR, 0.25, 3, 0.25 },
    } },
    { title = "ao_sec_helfer", rows = {
        { "helper", "isActive", "ao_ui_hlAktiv", KIND_SWITCH },
        { "helper", "wageLevel", "ao_ui_hlStufe", KIND_LIST,
            texts = { "ao_opt_azubi", "ao_opt_quer", "ao_opt_ausgelernt", "ao_opt_eigen" } },
        { "helper", "difficultyLevel", "ao_ui_hlNiveau", KIND_LIST,
            texts = { "ao_opt_auto", "ao_opt_leicht", "ao_opt_normal", "ao_opt_schwer", "ao_opt_eigenePreise" } },
        { "helper", "paymentMode", "ao_ui_hlModus", KIND_LIST, texts = { "ao_opt_stundenlohn", "ao_opt_festpreis" } },
        { "helper", "onlyOnSuccess", "ao_ui_hlNurErfolg", KIND_SWITCH },
        { "helper", "freeSupplies", "ao_ui_hlGratis", KIND_SWITCH },
        { "helper", "randomAvailability", "ao_ui_hlZufall", KIND_SWITCH },
    } },
    { title = "ao_sec_verbrauch", rows = {
        { "economy", "usageOnlyOwned", "ao_ui_vNurEigene", KIND_SWITCH },
        { "economy", "usageTwine", "ao_ui_vTwine", KIND_FACTOR, 0, 20, 0.5 },
        { "economy", "usageNet", "ao_ui_vNet", KIND_FACTOR, 0, 20, 0.5 },
        { "economy", "usageWrap", "ao_ui_vWrap", KIND_FACTOR, 0, 20, 0.5 },
    } },
    { title = "ao_sec_sprit", rows = {
        { "economy", "fuelEnabled", "ao_ui_spAktiv", KIND_SWITCH },
        { "economy", "fuelFactor", "ao_ui_spFaktor", KIND_FACTOR, 0.10, 4, 0.05 },
        { "economy", "fuelFactorRoad", "ao_ui_spFahrt", KIND_FACTOR, 0.10, 4, 0.05 },
        { "economy", "fuelPerKwh", "ao_ui_spKwh", KIND_FUEL, 0, 0.60, 0.01 },
        { "economy", "fuelLoadCurve", "ao_ui_spKurve", KIND_SWITCH },
        { "economy", "fuelDisplay", "ao_ui_spAnzeige", KIND_SWITCH },
    } },
    { title = "ao_sec_buch", rows = {
        { "economy", "cashBookEnabled", "ao_ui_buchAktiv", KIND_SWITCH },
        { "economy", "cashBookThreshold", "ao_ui_buchSchwelle", KIND_MONEY, 0, 2000, 50 },
        { "economy", "machineAccountsEnabled", "ao_ui_mkAktiv", KIND_SWITCH },
        { "economy", "fleetExport", "ao_ui_fpExport", KIND_LIST,
            texts = { "ao_opt_fpAus", "ao_opt_fpSpeichern", "ao_opt_fp5", "ao_opt_fp15", "ao_opt_fp60" } },
    } },
    { title = "ao_sec_produktion", hasProductions = true, rows = {
        { "economy", "productionEnabled", "ao_ui_prodAktiv", KIND_SWITCH },
        { "economy", "productionFactor", "ao_ui_prodFaktor", KIND_FACTOR, 0.25, 10, 0.25 },
        { "economy", "productionCostMode", "ao_ui_prodKosten", KIND_LIST,
            texts = { "ao_opt_kostenGleich", "ao_opt_kostenWurzel", "ao_opt_kostenVoll" } },
    } },
}

local FORMATTERS = {
    [KIND_FACTOR] = function(value) return "x" .. Formatter.number(value, 2) end,
    [KIND_PERCENT] = function(value, row) return Formatter.percent(value, row.digits or 1) end,
    [KIND_MONTHS] = function(value) return Formatter.number(value) .. " " .. Formatter.text("ao_unit_monate") end,
    [KIND_FUEL] = function(value)
        return value == 0 and Formatter.text("ao_ui_spKwhAus") or Formatter.number(value, 2) .. " l/kWh"
    end,
    [KIND_MONEY] = function(value, row)
        return Formatter.money(value) .. (row.unit ~= nil and " " .. Formatter.text(row.unit) or "")
    end,
}

--- Returns the values a setting offers and their texts.
function SettingRows.getChoices(row)
    local kind, texts = row[4], row.texts
    if kind == KIND_SWITCH then
        return { false, true }, TabletView.getTexts({ "ao_opt_aus", "ao_opt_an" })
    elseif kind == KIND_LIST then
        local values = {}
        for i = 1, #texts do
            values[i] = i - 1
        end
        return values, TabletView.getTexts(texts)
    end

    local values, valueTexts = {}, {}
    local min, max, step = row[5], row[6], row[7]
    for i = 0, Formatter.round((max - min) / step) do
        values[i + 1] = min + i * step
        valueTexts[i + 1] = FORMATTERS[kind](values[i + 1], row)
    end
    return values, valueTexts
end

--- Returns the choices for the speed of a single production.
function SettingRows.getSpeedChoices()
    local texts = {}
    for i, factor in ipairs(ProductionSpeed.CHOICES) do
        texts[i] = factor == 0 and Formatter.text("ao_opt_wieAlle") or "x" .. Formatter.number(factor, 2)
    end
    return ProductionSpeed.CHOICES, texts
end

--- Returns the place of the value that comes closest.
function SettingRows.findIndex(values, current)
    if type(current) == "boolean" then
        return current and 2 or 1
    end
    local bestIndex = 1
    for i, value in ipairs(values) do
        if math.abs(value - current) < math.abs(values[bestIndex] - current) then
            bestIndex = i
        end
    end
    return bestIndex
end
