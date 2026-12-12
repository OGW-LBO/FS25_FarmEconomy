-- Sorts the money types into the groups of the report and of the cash book. The ids are part
-- of the savegame files and of the tables other programs read.

ReportGroups = {}

ReportGroups.INCOME = "income"
ReportGroups.EXPENSE = "expense"
ReportGroups.INVESTMENT = "investment"
ReportGroups.CREDIT = "credit"

--- Taking and paying back a loan is no income, only the cash book lists it.
ReportGroups.LOAN = "kredit"

ReportGroups.LIST = {
    { id = "ernte", kind = ReportGroups.INCOME, text = "ao_rep_ernte" },
    { id = "produkte", kind = ReportGroups.INCOME, text = "ao_rep_produkte" },
    { id = "tiere", kind = ReportGroups.INCOME, text = "ao_rep_tiere" },
    { id = "ballenHolz", kind = ReportGroups.INCOME, text = "ao_rep_ballenHolz" },
    { id = "energie", kind = ReportGroups.INCOME, text = "ao_rep_energie" },
    { id = "auftraege", kind = ReportGroups.INCOME, text = "ao_rep_auftraege" },
    { id = "sonstEin", kind = ReportGroups.INCOME, text = "ao_rep_sonstEin" },
    { id = "betriebsmittel", kind = ReportGroups.EXPENSE, text = "ao_rep_betriebsmittel" },
    { id = "fahrzeugKosten", kind = ReportGroups.EXPENSE, text = "ao_rep_fahrzeugKosten" },
    { id = "gebaeudeKosten", kind = ReportGroups.EXPENSE, text = "ao_rep_gebaeudeKosten" },
    { id = "loehne", kind = ReportGroups.EXPENSE, text = "ao_rep_loehne" },
    { id = "zinsen", kind = ReportGroups.EXPENSE, text = "ao_rep_zinsen" },
    { id = "sonstAus", kind = ReportGroups.EXPENSE, text = "ao_rep_sonstAus" },
    { id = "investFahrzeuge", kind = ReportGroups.INVESTMENT, text = "ao_rep_investFahrzeuge" },
    { id = "investBau", kind = ReportGroups.INVESTMENT, text = "ao_rep_investBau" },
    { id = "investLand", kind = ReportGroups.INVESTMENT, text = "ao_rep_investLand" },
    { id = "investTiere", kind = ReportGroups.INVESTMENT, text = "ao_rep_investTiere" },
}

local GROUP_BY_STATISTIC = {
    harvestIncome = "ernte",
    soldProducts = "produkte",
    soldAnimals = "tiere",
    soldMilk = "tiere",
    soldWool = "tiere",
    soldEggs = "tiere",
    soldBales = "ballenHolz",
    soldWood = "ballenHolz",
    incomeBga = "energie",
    missionIncome = "auftraege",
    propertyIncome = "sonstEin",
    purchaseSeeds = "betriebsmittel",
    purchaseFertilizer = "betriebsmittel",
    purchaseFuel = "betriebsmittel",
    purchaseSaplings = "betriebsmittel",
    purchaseWater = "betriebsmittel",
    purchaseBales = "betriebsmittel",
    purchasePallets = "betriebsmittel",
    vehicleRunningCost = "fahrzeugKosten",
    vehicleLeasingCost = "fahrzeugKosten",
    propertyMaintenance = "gebaeudeKosten",
    productionCosts = "gebaeudeKosten",
    wagePayment = "loehne",
    loanInterest = "zinsen",
    newVehiclesCost = "investFahrzeuge",
    soldVehicles = "investFahrzeuge",
    newHandtoolsCost = "investFahrzeuge",
    soldHandtools = "investFahrzeuge",
    constructionCost = "investBau",
    soldBuildings = "investBau",
    fieldPurchase = "investLand",
    fieldSelling = "investLand",
    newAnimalsCost = "investTiere",
    loan = ReportGroups.LOAN,
}

--- Ids of all groups in the order of the cash book, the loan comes last.
ReportGroups.IDS = {}

local groupById = { [ReportGroups.LOAN] = { id = ReportGroups.LOAN, kind = ReportGroups.CREDIT, text = "ao_buch_kredit" } }
local indexById = {}

for i, group in ipairs(ReportGroups.LIST) do
    ReportGroups.IDS[i] = group.id
    groupById[group.id] = group
end
table.insert(ReportGroups.IDS, ReportGroups.LOAN)
for i, id in ipairs(ReportGroups.IDS) do
    indexById[id] = i
end

function ReportGroups.getGroup(moneyType, amount)
    if moneyType == MoneyType.VEHICLE_REPAIR then
        return "fahrzeugKosten"
    end
    local group = GROUP_BY_STATISTIC[MoneyTypes.getStatistic(moneyType) or ""]
    if group == nil then
        return amount >= 0 and "sonstEin" or "sonstAus"
    end
    return group
end

--- Returns the place of a group in ReportGroups.IDS.
function ReportGroups.getIndex(id)
    return indexById[id]
end

--- Unknown groups of an old file count by their sign.
function ReportGroups.getKind(id, amount)
    if groupById[id] ~= nil then
        return groupById[id].kind
    end
    return amount >= 0 and ReportGroups.INCOME or ReportGroups.EXPENSE
end

function ReportGroups.getTitle(id)
    return groupById[id] ~= nil and Formatter.text(groupById[id].text) or id
end
