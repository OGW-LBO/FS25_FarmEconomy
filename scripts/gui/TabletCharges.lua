-- The charges page of the farm computer: taxes, interest, wages and the safety brake.

TabletCharges = {}

local NUM_CHARGES, NUM_INFOS, NUM_HELPER_LINES = 7, 8, 15
--- From this line on the sums follow.
local FIRST_SUM = 6

local LEVELS = { [0] = "hl_stufeAzubi", [1] = "hl_stufeQuer", [2] = "hl_stufeAusgelernt", [3] = "hl_stufeEigen" }

local COLOR = TabletView.COLOR
local text, money, format, number = Formatter.text, Formatter.money, Formatter.format, Formatter.number

local function getSwitchText(value)
    return text(value == 1 and "ao_pc_an" or "ao_pc_aus")
end

local function formatRate(rate)
    return Formatter.percent(rate, 1)
end

local function getChargeLines(packet)
    local taxes = TabletView.getDueCharges(packet)
    local year = packet.fleetYear + packet.landYear + packet.loanYear + packet.helperYear
    local lastYear = packet.fleetLastYear + packet.landLastYear + packet.loanLastYear + packet.helperLastYear
    local function getNext(isEnabled, amount)
        return isEnabled == 1 and money(amount) or text("ao_pc_aus")
    end
    return {
        { "ao_pc_abFs", getNext(packet.fleetEnabled, packet.fleetNext), packet.fleetYear, packet.fleetLastYear, COLOR.expense },
        { "ao_pc_abGs", getNext(packet.landEnabled, packet.landNext), packet.landYear, packet.landLastYear, COLOR.expense },
        { "ao_pc_abKredit", "-", packet.loanYear, packet.loanLastYear, COLOR.expense },
        { "ao_pc_abLohn", "-", packet.helperYear, packet.helperLastYear, COLOR.expense },
        { "ao_pc_abZins", getNext(packet.interestEnabled, packet.interestNext), packet.interestYear, packet.interestLastYear, COLOR.good },
        { "ao_pc_abSumme", money(taxes), year, lastYear, COLOR.expense },
        { "ao_pc_abStrich", money(taxes - packet.interestNext), year - packet.interestYear, lastYear - packet.interestLastYear, COLOR.white },
    }
end

local function getInfoLines(packet)
    local billing = packet.fleetYearly == 1 and format("ao_pc_jaehrlichIn", number(packet.fleetMonthsToBill)) or text("ao_pc_monatlich")
    return {
        { "ao_pc_abFsInfo", format("ao_pc_abFsInfoWert", number(packet.fleetCount), number(packet.fleetIdle), number(packet.fleetSheltered)) },
        { "ao_pc_abFsAbrechnung", billing },
        { "ao_pc_abKarenz", format("ao_pc_monate", number(packet.graceMonths)) },
        { "ao_pc_abGsInfo", format("ao_pc_abGsInfoWert", money(packet.landValue), number(packet.landHa, 1), formatRate(packet.landRate)) },
        { "ao_pc_abZiInfo", format("ao_pc_abZiInfoWert", money(packet.interestBase), formatRate(packet.interestRate)) },
        { "ao_pc_abZiLetzte", money(packet.interestLast) },
        { "ao_pc_abKreditStand", money(packet.loan) },
        { "ao_pc_stWechsel", TabletView.getNextMonthText() },
    }
end

local function getCappingText(packet)
    if packet.cappingDay <= 0 then
        return text("ao_pc_brKeine")
    end
    return format("ao_pc_brKappungWert", number(math.max(0, packet.day - packet.cappingDay)), money(packet.cappingCharged),
        money(packet.cappingRequested), text(packet.cappingByBalance == 1 and "ao_pc_brGrundKonto" or "ao_pc_brGrundDeckel"))
end

local function getHelperLines(packet, budget)
    local isFixed = packet.helperFixed == 1
    local wage = isFixed and text("ao_pc_hlFestWert")
        or format("ao_pc_hlStufeWert", text(LEVELS[packet.helperLevel]), number(packet.helperFactor, 2))
    return {
        { "ao_pc_hlModul", getSwitchText(packet.helperEnabled) },
        { "ao_pc_hlModus", text(isFixed and "ao_pc_hlFest" or "ao_pc_hlStunde") },
        { "ao_pc_hlStufe", wage },
        { "ao_pc_hlZufall", text(packet.helperRandom == 1 and "ao_pc_hlZufallAn" or "ao_pc_hlZufallAus") },
        { "ao_pc_hlGratis", text(packet.helperFree == 1 and "ao_pc_hlGratisAn" or "ao_pc_hlGratisAus") },
        { "ao_pc_hlEinsatz", number(packet.helperWorking) },
        { "ao_pc_hlMonat", money(packet.helperMonth) },
        { "ao_pc_brModul", getSwitchText(packet.brakeEnabled) },
        { "ao_pc_brDeckel", format("ao_pc_brDeckelWert", formatRate(packet.brakeShare)) },
        { "ao_pc_brSchnitt", money(packet.brakeIncome) },
        { "ao_pc_brBudget", budget > 0 and money(budget) or text("ao_pc_brKeinBudget") },
        { "ao_pc_brHeute", money(packet.brakeToday) },
        { "ao_pc_brMindest", money(packet.brakeMinBalance) },
        { "ao_pc_brSpielraum", money(math.max(0, packet.brakeBalance - packet.brakeMinBalance)) },
        { "ao_pc_brKappung", getCappingText(packet) },
    }
end

local function fillLines(tablet, labelPrefix, valuePrefix, lines, count)
    for i = 1, count do
        local line = lines[i]
        TabletView.setText(tablet[labelPrefix .. i], line ~= nil and text(line[1]) or "", COLOR.grey)
        TabletView.setText(tablet[valuePrefix .. i], line ~= nil and line[2] or "", COLOR.white)
    end
end

local function fillCharges(tablet, lines)
    for i, line in ipairs(lines) do
        local label, nextCharge, year, lastYear, color = unpack(line)
        TabletView.setText(tablet["chargeLabel" .. i], text(label), i >= FIRST_SUM and COLOR.accent or COLOR.white)
        TabletView.setText(tablet["chargeNext" .. i], nextCharge, COLOR.grey)
        TabletView.setText(tablet["chargeYear" .. i], money(year), math.abs(year) >= 0.5 and color or COLOR.grey)
        TabletView.setText(tablet["chargeLastYear" .. i], money(lastYear), COLOR.grey)
    end
end

--- Shows how much of the budget of this day is used up.
local function fillBrake(tablet, packet, budget)
    local isShown = packet ~= nil and packet.brakeEnabled == 1 and budget > 0
    tablet.brakeTrack:setVisible(isShown)
    tablet.brakeBar:setVisible(isShown)
    tablet.brakeText:setText("")
    if isShown then
        local share = packet.brakeToday / budget
        local color = share >= 1 and COLOR.bad or share >= 0.7 and COLOR.medium or COLOR.income
        TabletView.setColor(tablet.brakeBar, color)
        TabletView.setBarWidth(tablet.brakeBar, share)
        TabletView.setText(tablet.brakeText, format("ao_pc_brBalken", money(packet.brakeToday), money(budget)), COLOR.grey)
    end
end

local function showLoading(tablet)
    for i = 1, NUM_CHARGES do
        TabletView.setText(tablet["chargeLabel" .. i], i == 1 and text("ao_pc_laedt") or "", COLOR.grey)
        for _, prefix in ipairs({ "chargeNext", "chargeYear", "chargeLastYear" }) do
            tablet[prefix .. i]:setText("")
        end
    end
    fillLines(tablet, "infoLabel", "infoValue", {}, NUM_INFOS)
    fillLines(tablet, "helperLabel", "helperValue", {}, NUM_HELPER_LINES)
    fillBrake(tablet, nil, 0)
    tablet.chargesFooter:setText("")
end

function TabletCharges.request(tablet)
    ChargesOverview.request(tablet.farmId)
end

function TabletCharges.fill(tablet)
    local packet = ChargesOverview.packets[tablet.farmId]
    if packet == nil then
        showLoading(tablet)
        return
    end
    local budget = packet.brakeIncome * packet.brakeShare
    fillCharges(tablet, getChargeLines(packet))
    fillLines(tablet, "infoLabel", "infoValue", getInfoLines(packet), NUM_INFOS)
    fillLines(tablet, "helperLabel", "helperValue", getHelperLines(packet, budget), NUM_HELPER_LINES)
    fillBrake(tablet, packet, budget)
    TabletView.setText(tablet.chargesFooter, text("ao_pc_abFuss"), COLOR.grey)
end

FarmTablet.registerPage(FarmTablet.CHARGES, TabletCharges)
