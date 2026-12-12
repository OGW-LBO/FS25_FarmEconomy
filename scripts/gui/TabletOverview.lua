-- The first app of the farm computer: property, results and the last six months.

TabletOverview = {}

local NUM_MONTHS = 6
local NUM_FACTS = 8

local COLOR = TabletView.COLOR
local text, money, format, number = Formatter.text, Formatter.money, Formatter.format, Formatter.number

local SNAPSHOT_INDEX = {}
for i, value in ipairs(FarmSnapshot.VALUES) do
    SNAPSHOT_INDEX[value.key] = i
end

local function getSnapshotValue(report, key)
    return report ~= nil and report.snapshot[SNAPSHOT_INDEX[key]] or nil
end

local function formatMoney(value)
    return value ~= nil and money(value) or "-"
end

local function fillTile(tablet, index, label, value, color, sub)
    TabletView.setText(tablet["overviewLabel" .. index], text(label), COLOR.grey)
    TabletView.setText(tablet["overviewValue" .. index], value, color)
    TabletView.setText(tablet["overviewSub" .. index], sub, COLOR.grey)
end

local function getNetWorthChange(report)
    if report == nil or not report.hasSnapshotComparison then
        return text("ao_pc_stNettoSub")
    end
    local now, before = getSnapshotValue(report, "netWorth"), report.lastYearSnapshot[SNAPSHOT_INDEX.netWorth]
    if math.abs(before) < 1 then
        return text("ao_pc_stNettoSub")
    end
    return format("ao_pc_stVorjahr", string.format("%+d %%", Formatter.round((now - before) / math.abs(before) * 100)))
end

local function fillTiles(tablet, report, book)
    local balance = FarmAccess.getBalance(tablet.farmId)
    fillTile(tablet, 1, "ao_pc_stKonto", money(balance), balance >= 0 and COLOR.white or COLOR.bad,
        format("ao_pc_stKredit", money(FarmAccess.getLoan(tablet.farmId))))
    fillTile(tablet, 2, "ao_pc_stNetto", formatMoney(getSnapshotValue(report, "netWorth")), COLOR.white, getNetWorthChange(report))
    if book == nil then
        fillTile(tablet, 3, "ao_pc_stMonat", "-", COLOR.white, text("ao_pc_laedt"))
        fillTile(tablet, 4, "ao_pc_stJahr", "-", COLOR.white, "")
        return
    end
    local month = TabletView.getSums(book, GameClock.getYear(), GameClock.getPeriod())
    local year = TabletView.getSums(book, GameClock.getYear())
    local monthResult, yearResult = month.income - month.expense, year.income - year.expense
    fillTile(tablet, 3, "ao_pc_stMonat", money(monthResult), monthResult >= 0 and COLOR.good or COLOR.bad,
        format("ao_pc_stEinAus", money(month.income), money(month.expense)))
    fillTile(tablet, 4, "ao_pc_stJahr", money(yearResult), yearResult >= 0 and COLOR.good or COLOR.bad,
        format("ao_pc_stInvest", money(year.investment)))
end

local function fillAssets(tablet, report)
    local loan = FarmAccess.getLoan(tablet.farmId)
    local assets = {
        { "ao_pc_stGeld", FarmAccess.getBalance(tablet.farmId), COLOR.income },
        { "ao_pc_stFahrzeuge", getSnapshotValue(report, "vehicles"), COLOR.investment },
        { "ao_pc_stGebaeude", getSnapshotValue(report, "buildings"), COLOR.investment },
        { "ao_pc_stLand", getSnapshotValue(report, "land"), COLOR.investment },
        { "ao_pc_stKreditPosten", loan, COLOR.credit, loan > 0 and COLOR.bad or nil },
    }
    local largest = 1
    for _, asset in ipairs(assets) do
        largest = math.max(largest, math.abs(asset[2] or 0))
    end
    for i, asset in ipairs(assets) do
        TabletView.setText(tablet["assetLabel" .. i], text(asset[1]), COLOR.white)
        TabletView.setText(tablet["assetValue" .. i], formatMoney(asset[2]), asset[4] or COLOR.white)
        TabletView.setColor(tablet["assetBar" .. i], asset[3])
        TabletView.setBarWidth(tablet["assetBar" .. i], math.abs(asset[2] or 0) / largest)
    end
end

--- Returns the facts about the machines and the one with the highest costs per hour.
local function getMachineFacts(packet)
    if packet == nil or packet.period ~= MachineReport.YEAR then
        return "-", "-", "-"
    end
    local numLeased, costs, expensive = 0, 0, nil
    for _, entry in ipairs(packet.entries) do
        costs = costs + entry.sum
        numLeased = numLeased + (entry.isLeased and 1 or 0)
        if entry.hasMotor and entry.hours >= 1 and (expensive == nil or entry.costsPerHour > expensive.costsPerHour) then
            expensive = entry
        end
    end
    return format("ao_pc_stMaschinenWert", #packet.entries, numLeased), money(costs),
        expensive ~= nil and format("ao_pc_stTeuerWert", expensive.name, money(expensive.costsPerHour)) or "-"
end

local function fillFacts(tablet, report, machines, charges)
    local fieldHa, landHa = getSnapshotValue(report, "fieldHa"), getSnapshotValue(report, "landHa")
    local numMachines, machineCosts, expensive = getMachineFacts(machines)
    local facts = {
        { "ao_pc_stFelder", fieldHa ~= nil and format("ao_pc_stFelderWert", number(fieldHa, 1), number(landHa, 1)) or "-" },
        { "ao_pc_stMaschinen", numMachines },
        { "ao_pc_stMkJahr", machineCosts },
        { "ao_pc_stTeuer", expensive },
        { "ao_pc_stAbgaben", charges ~= nil and money(TabletView.getDueCharges(charges)) or "-" },
        { "ao_pc_stWechsel", TabletView.getNextMonthText() },
        { "ao_pc_stHelfer", charges ~= nil and number(charges.helperWorking) or "-" },
        { "ao_pc_stLohn", charges ~= nil and money(charges.helperYear) or "-" },
    }
    for i = 1, NUM_FACTS do
        TabletView.setText(tablet["factLabel" .. i], text(facts[i][1]), COLOR.grey)
        TabletView.setText(tablet["factValue" .. i], facts[i][2], COLOR.white)
    end
end

local function getLastMonths(book)
    local months = {}
    local year, month = GameClock.getYear(), GameClock.getPeriod()
    for i = NUM_MONTHS, 1, -1 do
        months[i] = TabletView.getSums(book, year, month)
        months[i].month = month
        month = month - 1
        if month < 1 then
            year, month = year - 1, GameClock.MONTHS_PER_YEAR
        end
    end
    return months
end

local function fillMonths(tablet, book)
    local months = getLastMonths(book)
    local largest = 1
    for _, month in ipairs(months) do
        largest = math.max(largest, month.income, month.expense)
    end
    for i, month in ipairs(months) do
        TabletView.setBarHeight(tablet["incomeBar" .. i], month.income / largest)
        TabletView.setBarHeight(tablet["expenseBar" .. i], month.expense / largest)
        local label, color = Formatter.monthName(month.month), COLOR.grey
        if month.isFound and (month.income ~= 0 or month.expense ~= 0) then
            local result = month.income - month.expense
            label = label .. "  " .. money(result)
            color = result >= 0 and COLOR.good or COLOR.bad
        end
        TabletView.setText(tablet["monthLabel" .. i], label, color)
    end
end

function TabletOverview.request(tablet)
    CashBook.request(tablet.farmId, 0)
    ChargesOverview.request(tablet.farmId)
    AnnualReport.request(tablet.farmId)
    MachineReport.request(tablet.farmId, MachineReport.YEAR)
end

function TabletOverview.fill(tablet)
    local farmId = tablet.farmId
    local report, book = AnnualReport.packets[farmId], CashBook.packets[farmId]
    fillTiles(tablet, report, book)
    fillAssets(tablet, report)
    fillFacts(tablet, report, MachineReport.packets[farmId], ChargesOverview.packets[farmId])
    fillMonths(tablet, book)
end

FarmTablet.registerPage(FarmTablet.OVERVIEW, TabletOverview)
