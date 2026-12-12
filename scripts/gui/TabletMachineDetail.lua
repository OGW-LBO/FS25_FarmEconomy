-- The right side of the machines page: all figures of the chosen machine.

TabletMachineDetail = {}

local NUM_LINES = 13

local COLOR = TabletView.COLOR
local text, money, format, number = Formatter.text, Formatter.money, Formatter.format, Formatter.number

local function getFuelText(entry)
    local parts = {}
    for _, fuel in ipairs(entry.fuel) do
        local fillType = g_fillTypeManager:getFillTypeByName(fuel.name)
        table.insert(parts, number(fuel.liters) .. " l " .. (fillType ~= nil and fillType.title or fuel.name))
    end
    if #parts == 0 then
        return "-"
    elseif entry.litersPerHour ~= nil then
        table.insert(parts, number(entry.litersPerHour, 1) .. " l/h")
    end
    return table.concat(parts, ", ")
end

local function getAreaText(entry)
    local area = number(entry.area, 2) .. " ha"
    if entry.litersPerHa ~= nil then
        return area .. ", " .. number(entry.litersPerHa, 1) .. " l/ha"
    end
    return area
end

--- Tells whether leasing would have been cheaper.
local function getHint(tablet, entry)
    if entry.leasingCosts ~= nil and (entry.isLeasingBetter or entry.hours >= 1) then
        local key = entry.isLeasingBetter and "ao_mk_dLeasingBesser" or "ao_mk_dLeasingVgl"
        return format(key, money(entry.leasingCosts), money(entry.ownership)), entry.isLeasingBetter and COLOR.medium or COLOR.grey
    elseif entry.isUsed and tablet.fleet.period == MachineReport.TOTAL then
        return text("ao_mk_dAltbestand"), COLOR.grey
    end
    return "", COLOR.grey
end

local function getAverages(entry)
    if entry.costsPerHour == nil and entry.costsPerHa == nil then
        return "-"
    end
    return format("ao_mk_dJeWert", entry.costsPerHour ~= nil and money(entry.costsPerHour) or "-",
        entry.costsPerHa ~= nil and money(entry.costsPerHa) or "-")
end

local function getLines(entry)
    return {
        { "ao_mk_dStunden", format("ao_mk_dStundenWert", number(entry.hours, 1), number(entry.days)) },
        { "ao_mk_dAuslastung", entry.hoursPerMonth ~= nil and format("ao_mk_dAuslastungWert", number(entry.hoursPerMonth, 1)) or "-" },
        { "ao_mk_dZustand", Formatter.percent(entry.condition, 0), TabletFleet.getConditionColor(entry.condition) },
        { "ao_mk_dKraftstoff", getFuelText(entry) },
        { "ao_mk_dFlaeche", getAreaText(entry) },
        { "ao_mk_lWert", money(entry.depreciation) },
        { "ao_mk_lRep", money(entry.repair) },
        { "ao_mk_lSprit", money(entry.fuelCosts) },
        { "ao_mk_dLeasing", money(entry.leasing) },
        { "ao_mk_lFuhrpark", money(entry.fleetTax) },
        { "ao_mk_dSumme", money(entry.sum) },
        { "ao_mk_dJe", getAverages(entry) },
        { "ao_mk_dEinsatz", format("ao_mk_dEinsatzWert", money(entry.wages), money(entry.supplies)) },
    }
end

--- entry is nil while no machine is listed.
function TabletMachineDetail.fill(tablet, entry)
    TabletFleet.setImage(tablet.detailImage, entry)
    local lines = {}
    if entry ~= nil then
        TabletView.setText(tablet.detailName, entry.name, COLOR.white)
        TabletView.setText(tablet.detailStatus, format("ao_mk_dStatus",
            text(entry.isLeased and "ao_mk_geleast" or "ao_mk_eigentum"), money(entry.value)), COLOR.grey)
        TabletView.setText(tablet.detailSub, getHint(tablet, entry))
        lines = getLines(entry)
    else
        for _, id in ipairs({ "detailName", "detailStatus", "detailSub" }) do
            tablet[id]:setText("")
        end
    end
    for i = 1, NUM_LINES do
        local line = lines[i] or { "", "" }
        TabletView.setText(tablet["detailLabel" .. i], line[1] ~= "" and text(line[1]) or "", COLOR.grey)
        TabletView.setText(tablet["detailValue" .. i], line[2], line[3] or COLOR.white)
    end
end
