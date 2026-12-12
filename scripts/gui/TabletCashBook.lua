-- The cash book of the farm computer: sums of a month or a year, where the money went and the
-- single bookings.

TabletCashBook = {}

local VIEW_YEAR = 2
local NUM_RANKS = 8
local NUM_ROWS = 12
local MIN_AMOUNT = 0.5

local COLOR = TabletView.COLOR
local KIND_COLORS = { [ReportGroups.EXPENSE] = COLOR.expense, [ReportGroups.INVESTMENT] = COLOR.investment }
local text, money, format = Formatter.text, Formatter.money, Formatter.format

--- Returns the months or the years of the book, the newest first.
local function getPeriods(packet, isYearView)
    local periods, seen = {}, {}
    for _, month in ipairs(packet.months) do
        if not isYearView then
            table.insert(periods, { key = month.key, year = month.year, month = month.month, monthKey = month.key,
                text = HtmlPage.monthAndYear(month.month, month.year) })
        elseif not seen[month.year] then
            seen[month.year] = true
            table.insert(periods, { key = month.year, year = month.year, monthKey = month.key, text = format("ao_buch_jahr", month.year) })
        end
    end
    return periods
end

local function getPeriod(tablet, packet)
    local periods = getPeriods(packet, tablet.book.view == VIEW_YEAR)
    local index = 1
    for i, period in ipairs(periods) do
        if period.key == tablet.book.periodKey then
            index = i
        end
    end
    return periods[index], periods, index
end

--- Sums up the groups of all months that match.
local function getGroupSums(packet, year, month, lastMonth)
    local sums = {}
    for _, entry in ipairs(packet.months) do
        if entry.year == year and (month == nil or entry.month == month) and (lastMonth == nil or entry.month <= lastMonth) then
            for i, id in ipairs(ReportGroups.IDS) do
                sums[id] = (sums[id] or 0) + entry.values[i]
            end
        end
    end
    return sums
end

local function fillTiles(tablet, period, packet)
    local sums = TabletView.getSums(packet, period ~= nil and period.year or 0, period ~= nil and period.month or nil)
    local balance = sums.income - sums.expense - sums.investment + sums.credit
    local tiles = {
        { "ao_buch_ein", sums.income, COLOR.income },
        { "ao_buch_aus", sums.expense, COLOR.expense },
        { "ao_buch_inv", sums.investment, COLOR.investment },
        { "ao_buch_saldo", balance, balance >= 0 and COLOR.income or COLOR.bad },
    }
    for i, tile in ipairs(tiles) do
        TabletView.setText(tablet["bookLabel" .. i], text(tile[1]), COLOR.grey)
        TabletView.setText(tablet["bookValue" .. i], money(tile[2]), tile[3])
    end
end

local function getRanking(period, packet)
    local ranking = {}
    for id, amount in pairs(period ~= nil and getGroupSums(packet, period.year, period.month) or {}) do
        local kind = ReportGroups.getKind(id, amount)
        if KIND_COLORS[kind] ~= nil and math.abs(amount) >= MIN_AMOUNT then
            table.insert(ranking, { title = ReportGroups.getTitle(id), amount = math.abs(amount), color = KIND_COLORS[kind] })
        end
    end
    table.sort(ranking, function(a, b) return a.amount > b.amount end)
    return ranking
end

local function fillRanking(tablet, ranking)
    for i = 1, NUM_RANKS do
        local entry = ranking[i]
        TabletView.setText(tablet["rankLabel" .. i], entry ~= nil and entry.title or "", COLOR.white)
        TabletView.setText(tablet["rankValue" .. i], entry ~= nil and money(entry.amount) or "", COLOR.white)
        TabletView.setBarWidth(tablet["rankBar" .. i], entry ~= nil and math.max(0.01, entry.amount / ranking[1].amount) or 0)
        if entry ~= nil then
            TabletView.setColor(tablet["rankBar" .. i], entry.color)
        end
    end
end

local function getRowTitle(row)
    local title = CashBook.getTitle(row.category, row.group)
    if row.vehicle ~= nil and row.vehicle ~= "" then
        return title .. ", " .. row.vehicle
    end
    return title
end

local function fillRows(tablet, rows, month)
    local book = tablet.book
    book.start = TabletView.limitStart(book.start, #rows, NUM_ROWS)
    TabletView.updateScrollBar(tablet, "bookScroll", book.start, #rows, NUM_ROWS)
    for i = 1, NUM_ROWS do
        local row = rows[book.start + i]
        if row == nil then
            for _, prefix in ipairs({ "rowTime", "rowText", "rowAmount" }) do
                tablet[prefix .. i]:setText("")
            end
        else
            local time = string.format("%d. %s  %s", row.day, month, row.isSum and text("ao_buch_tagessumme") or row.time)
            TabletView.setText(tablet["rowTime" .. i], time, COLOR.grey)
            TabletView.setText(tablet["rowText" .. i], getRowTitle(row), COLOR.white)
            TabletView.setText(tablet["rowAmount" .. i], money(row.amount), row.amount >= 0 and COLOR.income or COLOR.bad)
        end
    end
end

local function getChange(now, before)
    return before >= 1 and string.format("%+d %%", Formatter.round((now - before) / before * 100)) or nil
end

local function getInAndOut(groupSums)
    local sums = { income = 0, expense = 0, investment = 0, credit = 0 }
    for id, amount in pairs(groupSums) do
        local kind = ReportGroups.getKind(id, amount)
        sums[kind] = sums[kind] + amount
    end
    return sums.income, math.abs(sums.expense)
end

--- Compares a month with the one before, the running year with the same months of the last one.
local function getComparison(packet, period)
    local now, before, key, reference
    if period.month ~= nil then
        local year, month = period.year, period.month - 1
        if month < 1 then
            year, month = year - 1, GameClock.MONTHS_PER_YEAR
        end
        now, before = getGroupSums(packet, period.year, period.month), getGroupSums(packet, year, month)
        key, reference = "ao_buch_vglMonat", Formatter.monthName(month)
    else
        local lastMonth = period.year == GameClock.getYear() and GameClock.getPeriod() or nil
        now, before = getGroupSums(packet, period.year, nil, lastMonth), getGroupSums(packet, period.year - 1, nil, lastMonth)
        key, reference = "ao_buch_vglJahr", format("ao_buch_jahr", period.year - 1)
    end
    local income, expense = getInAndOut(now)
    local lastIncome, lastExpense = getInAndOut(before)
    local parts = {}
    for textKey, change in pairs({ ao_buch_vglEin = getChange(income, lastIncome) or false,
            ao_buch_vglAus = getChange(expense, lastExpense) or false }) do
        if change then
            table.insert(parts, format(textKey, change))
        end
    end
    table.sort(parts)
    return #parts > 0 and format(key, reference, table.concat(parts, ", ")) or text("ao_buch_fussDatei")
end

function TabletCashBook.prepare(tablet)
    tablet.book.periodKey = nil
    TabletView.setOptions(tablet.bookViewOption, TabletView.getTexts({ "ao_buch_ansMonat", "ao_buch_ansJahr" }), tablet.book.view)
end

function TabletCashBook.request(tablet)
    local packet = CashBook.packets[tablet.farmId]
    local period = packet ~= nil and getPeriod(tablet, packet) or nil
    CashBook.request(tablet.farmId, period ~= nil and tablet.book.periodKey ~= nil and period.monthKey or 0)
end

function TabletCashBook.scroll(tablet, numRows)
    tablet.book.start = tablet.book.start + numRows
end

function TabletCashBook.fill(tablet)
    local packet = CashBook.packets[tablet.farmId] or { months = {}, rows = {}, monthKey = 0 }
    local period, periods, index = getPeriod(tablet, packet)
    local texts = {}
    for i, entry in ipairs(periods) do
        texts[i] = entry.text
    end
    TabletView.setOptions(tablet.bookPeriodOption, texts, index)

    fillTiles(tablet, period, packet)
    local ranking = getRanking(period, packet)
    fillRanking(tablet, ranking)
    local rows = period ~= nil and period.monthKey == packet.monthKey and packet.rows or {}
    fillRows(tablet, rows, Formatter.monthName(math.max(1, packet.monthKey % 100)))

    local isEmpty = period == nil or (#ranking == 0 and #rows == 0)
    TabletView.setText(tablet.bookFooter, isEmpty and text("ao_buch_leer") or getComparison(packet, period), COLOR.grey)
end

function FarmTablet:onClickBookView(state)
    self.book.view, self.book.periodKey, self.book.start = state, nil, 0
    self:requestData()
    self:fill()
end

function FarmTablet:onClickBookPeriod(state)
    local packet = CashBook.packets[self.farmId]
    if packet ~= nil then
        local _, periods = getPeriod(self, packet)
        self.book.periodKey, self.book.start = periods[state] ~= nil and periods[state].key or nil, 0
        self:requestData()
        self:fill()
    end
end

FarmTablet.registerPage(FarmTablet.CASH_BOOK, TabletCashBook)
