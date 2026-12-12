-- The tables other mods read. FS25_FarmOverview shows the report, FS25_CoworkerHUD the fuel
-- consumption, so these names and the fields of the report must not change.

PublicInterface = {}

AgrarOekonomie = {}
AOBericht = {}
AOSettingsPage = {}
DieselVerbrauch = {}

--- Kinds of the booking groups in the report.
local KINDS = {
    [ReportGroups.INCOME] = "ein",
    [ReportGroups.EXPENSE] = "aus",
    [ReportGroups.INVESTMENT] = "inv",
}

--- The booking groups: id, kind and the key of the text.
AOBericht.GRUPPEN = {}
for i, group in ipairs(ReportGroups.LIST) do
    AOBericht.GRUPPEN[i] = { id = group.id, art = KINDS[group.kind], label = group.text }
end

--- Names of the values in "stand" and "standVorjahr".
AOBericht.STAND = {}
for i, value in ipairs(FarmSnapshot.VALUES) do
    AOBericht.STAND[i] = value.attribute
end

--- The last report of the own farm, every report is a new table.
AOBericht.paket = nil

--- Asks for a new report, on a client it arrives later.
function AOBericht.anfordern()
    local farmId = FarmAccess.getLocalFarmId()
    if farmId ~= nil then
        AnnualReport.request(farmId)
    end
end

function AOBericht.monatsName(period)
    return Formatter.monthName(period)
end

function AOSettingsPage.getText(key)
    return Formatter.text(key)
end

function AgrarOekonomie.formatGeld(value)
    return Formatter.money(value)
end

--- Returns the liters per hour, the mode, its name and the text to show, or nil.
function DieselVerbrauch.getAnzeige(vehicle)
    return FuelDisplay.getValues(vehicle)
end

--- Returns the liters per hour of the game and those with the settings of this mod.
function DieselVerbrauch.berechneLiterJeStunde(vehicle, isFullLoad)
    return FuelUsage.getLitersPerHour(vehicle, isFullLoad)
end

--- Offers a report to other mods. Those of other farms are only for admins at the farm computer.
function PublicInterface.onReport(packet)
    if packet.farmId ~= FarmAccess.getLocalFarmId() then
        return
    end
    local report = { von = packet.from, bis = packet.to, vergleich = packet.hasComparison,
        standVergleich = packet.hasSnapshotComparison, stand = packet.snapshot, standVorjahr = packet.lastYearSnapshot, gruppen = {} }
    for i, group in ipairs(packet.groups) do
        report.gruppen[i] = { jetzt = group.now, vorjahr = group.lastYear }
    end
    AOBericht.paket = report
end

function PublicInterface.reset()
    AOBericht.paket = nil
end
