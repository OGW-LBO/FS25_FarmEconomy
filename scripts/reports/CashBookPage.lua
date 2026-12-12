-- Builds the page of the cash book step by step, so the game keeps running smoothly.

CashBookPage = {}

local MAX_MONTHS = 24
local MAX_TOP_ROWS = 12
local ROWS_PER_STEP = 250

local COLORS = {
    [ReportGroups.INCOME] = "1",
    [ReportGroups.EXPENSE] = "2",
    [ReportGroups.INVESTMENT] = "3",
    [ReportGroups.CREDIT] = "6",
}

local function newSums()
    return { income = 0, expense = 0, investment = 0, credit = 0 }
end

--- Income and loans keep their sign, costs count as positive amounts.
local function addAmount(sums, kind, amount)
    if kind == ReportGroups.EXPENSE or kind == ReportGroups.INVESTMENT then
        amount = -amount
    end
    sums[kind] = sums[kind] + amount
end

local function getBalance(sums)
    return sums.income - sums.expense - sums.investment + sums.credit
end

--- Keeps the largest rows in order, so the page never has to sort all of them.
local function addToTop(top, row)
    local position = #top + 1
    while position > 1 and math.abs(top[position - 1].amount) < math.abs(row.amount) do
        position = position - 1
    end
    if position <= MAX_TOP_ROWS then
        table.insert(top, position, row)
        top[MAX_TOP_ROWS + 1] = nil
    end
end

local function addRow(data, row)
    local key = GameClock.getMonthKey(row.year, row.month)
    local month = data.monthsByKey[key]
    if month == nil then
        month = newSums()
        month.key, month.year, month.month, month.groups = key, row.year, row.month, {}
        data.monthsByKey[key] = month
        table.insert(data.months, month)
    end
    local kind = ReportGroups.getKind(row.group, row.amount)
    addAmount(month, kind, row.amount)
    addAmount(data.sums, kind, row.amount)
    month.groups[row.group] = (month.groups[row.group] or 0) + row.amount

    local group = data.groupsById[row.group]
    if group == nil then
        group = { id = row.group, name = ReportGroups.getTitle(row.group), kind = kind, color = COLORS[kind], amount = 0 }
        data.groupsById[row.group] = group
        table.insert(data.groups, group)
    end
    group.amount = group.amount + row.amount
    data.farmIds[row.farmId] = true
    data.numRows = data.numRows + 1
    if row.balance ~= nil then
        table.insert(data.points, { title = HtmlPage.monthAndYear(row.month, row.year), value = row.balance })
    end
    if not row.isSum then
        addToTop(row.amount > 0 and data.topIncome or data.topExpenses, row)
    end
end

local function getFarmNames(farmIds)
    local names = {}
    for farmId in pairs(farmIds) do
        table.insert(names, FarmAccess.getFarmName(farmId))
    end
    table.sort(names)
    return table.concat(names, ", ")
end

local function getRange(months)
    local first, last = months[1], months[#months]
    local from = HtmlPage.monthAndYear(first.month, first.year)
    if first == last then
        return from
    end
    return Formatter.format("ao_buch_vonBis", from, HtmlPage.monthAndYear(last.month, last.year))
end

local function getTiles(sums)
    local tiles = { HtmlPage.tile(Formatter.text("ao_buch_saldo"), Formatter.signedMoney(getBalance(sums)), nil, true) }
    for _, column in ipairs(CashBookCharts.COLUMNS) do
        table.insert(tiles, HtmlPage.tile(Formatter.text(column.text), Formatter.money(sums[column.key]), column.color))
    end
    if math.abs(sums.credit) > 0.5 then
        table.insert(tiles, HtmlPage.tile(Formatter.text("ao_buch_kredit"), Formatter.signedMoney(sums.credit), "6"))
    end
    return '<div class="tiles">' .. table.concat(tiles) .. "</div>"
end

local function getRanking(groups, firstKind, secondKind)
    local entries = {}
    for _, group in ipairs(groups) do
        if group.kind == firstKind or group.kind == secondKind then
            table.insert(entries, group)
        end
    end
    table.sort(entries, function(a, b) return math.abs(a.amount) > math.abs(b.amount) end)
    return CashBookCharts.drawRanking(entries)
end

local function getTopTable(top)
    if #top == 0 then
        return ""
    end
    local cells = {}
    for i, row in ipairs(top) do
        cells[i] = { HtmlPage.monthAndYear(row.month, row.year) .. ", " .. row.time, CashBook.getTitle(row.category, row.group),
            row.vehicle or "", Formatter.signedMoney(row.amount) }
    end
    local headers = { Formatter.text("ao_buch_spZeit"), Formatter.text("ao_buch_spGruppe"), Formatter.text("ao_buch_spFahrzeug"),
        Formatter.text("ao_buch_spBetrag") }
    return HtmlPage.table(headers, cells, 3)
end

local function getMonthTable(data)
    local headers, totals = { Formatter.text("ao_buch_spGruppe") }, { Formatter.text("ao_buch_saldo"), isSum = true }
    for _, month in ipairs(data.months) do
        table.insert(headers, HtmlPage.monthAndYear(month.month, month.year))
        table.insert(totals, Formatter.signedMoney(month.balance))
    end
    table.insert(headers, Formatter.text("ao_buch_spGesamt"))
    table.insert(totals, Formatter.signedMoney(getBalance(data.sums)))

    local rows = {}
    for _, id in ipairs(ReportGroups.IDS) do
        local group = data.groupsById[id]
        if group ~= nil then
            local row = { group.name }
            for _, month in ipairs(data.months) do
                table.insert(row, month.groups[id] ~= nil and Formatter.money(month.groups[id]) or "-")
            end
            table.insert(row, Formatter.money(group.amount))
            table.insert(rows, row)
        end
    end
    table.insert(rows, totals)
    return HtmlPage.table(headers, rows, 1)
end

local function getLegend(entries)
    local legend = {}
    for i, entry in ipairs(entries) do
        legend[i] = { entry[1], Formatter.text(entry[2]) }
    end
    return HtmlPage.legend(legend)
end

local function card(title, hint, content)
    return HtmlPage.card(Formatter.text(title), Formatter.text(hint), content)
end

--- Parts of the page, every one is built in a step of its own.
local BLOCKS = {
    function(data) return getTiles(data.sums) end,
    function(data)
        return card("ao_buch_monate", "ao_buch_monateHin", CashBookCharts.drawMonths(data.months)
            .. getLegend({ { "1", "ao_buch_ein" }, { "2", "ao_buch_aus" }, { "3", "ao_buch_inv" } }))
    end,
    function(data)
        return card("ao_buch_saldoMon", "ao_buch_saldoHin", CashBookCharts.drawBalances(data.months)
            .. getLegend({ { "1", "ao_buch_plus" }, { "negative", "ao_buch_minus" } }))
    end,
    function(data)
        return card("ao_buch_weg", "ao_buch_wegHin", getRanking(data.groups, ReportGroups.EXPENSE, ReportGroups.INVESTMENT)
            .. getLegend({ { "2", "ao_buch_laufend" }, { "3", "ao_buch_inv" } }))
    end,
    function(data)
        return card("ao_buch_her", "ao_buch_herHin", getRanking(data.groups, ReportGroups.INCOME, ReportGroups.CREDIT))
    end,
    function(data)
        local isOneFarm = next(data.farmIds, next(data.farmIds)) == nil
        return card("ao_buch_konto", "ao_buch_kontoHin", isOneFarm and CashBookCharts.drawAccount(data.points) or "")
    end,
    function(data) return card("ao_buch_topAus", "ao_buch_topHin", getTopTable(data.topExpenses)) end,
    function(data) return card("ao_buch_topEin", "ao_buch_topHin", getTopTable(data.topIncome)) end,
    function(data)
        return "<details><summary>" .. HtmlPage.text("ao_buch_alle") .. '</summary><div class="card"><div class="scroll">'
            .. getMonthTable(data) .. "</div></div></details>"
    end,
}

local function finishData(data)
    table.sort(data.months, function(a, b) return a.key < b.key end)
    for _, month in ipairs(data.months) do
        month.balance = getBalance(month)
    end
end

local function write(data, blocks)
    local subtitle = string.format("%s, %s, %d %s", getFarmNames(data.farmIds), getRange(data.months), data.numRows,
        Formatter.text("ao_buch_buchungen"))
    SavegameStore.writeText(CashBookStorage.getPath("html"), HtmlPage.build(Formatter.text("ao_buch_titel"), subtitle, blocks, Formatter.text("ao_buch_fuss")))
end

--- Returns a job for the frame queue that writes the page of the last two years. The game may
--- renew the folder of the savegame meanwhile, so the path is taken at the end.
function CashBookPage.createJob(rows)
    local data = { months = {}, monthsByKey = {}, groups = {}, groupsById = {}, sums = newSums(), points = {},
        topIncome = {}, topExpenses = {}, farmIds = {}, numRows = 0 }
    local lastRow = rows[#rows]
    local firstMonth = lastRow.year * 12 + lastRow.month - MAX_MONTHS
    local position, numRows, blocks = 1, #rows, {}

    return function()
        if position <= numRows then
            for i = position, math.min(numRows, position + ROWS_PER_STEP - 1) do
                if rows[i].year * 12 + rows[i].month > firstMonth then
                    addRow(data, rows[i])
                end
            end
            position = position + ROWS_PER_STEP
            return false
        elseif #blocks < #BLOCKS then
            if #blocks == 0 then
                finishData(data)
            end
            table.insert(blocks, BLOCKS[#blocks + 1](data))
            return false
        end
        write(data, blocks)
        return true
    end
end
