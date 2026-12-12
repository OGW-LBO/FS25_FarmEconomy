-- Draws the charts of the cash book page.

CashBookCharts = {}

--- Columns of a month: value, text and color.
CashBookCharts.COLUMNS = {
    { key = "income", text = "ao_buch_ein", color = "1" },
    { key = "expense", text = "ao_buch_aus", color = "2" },
    { key = "investment", text = "ao_buch_inv", color = "3" },
}

local WIDTH = HtmlPage.WIDTH
local LEFT, RIGHT = 76, 16
local MAX_POINTS = 600
local NUM_POINT_LABELS = 60

--- Returns a large amount in a few characters.
local function shorten(value)
    local amount = math.abs(value)
    if amount >= 1000000 then
        return Formatter.number(value / 1000000, 1) .. "M"
    elseif amount >= 1000 then
        return Formatter.number(value / 1000, 0) .. "K"
    end
    return Formatter.number(value, 0)
end

--- Returns a round step that needs about numSteps steps to the largest value.
local function getAxisStep(maxValue, numSteps)
    local raw = math.max(maxValue, 1) / numSteps
    local magnitude = 10 ^ math.floor(math.log(raw) / math.log(10))
    for _, factor in ipairs({ 1, 2, 2.5, 5 }) do
        if magnitude * factor >= raw then
            return magnitude * factor
        end
    end
    return magnitude * 10
end

--- Draws a column from the base line, a negative height points down.
local function column(x, baseY, width, height, color, title)
    local size = math.max(math.abs(height), 0.5)
    local radius = math.min(4, width / 2, size)
    local direction = height < 0 and 1 or -1
    local sweep = height < 0 and 0 or 1
    return string.format('<path d="M%.1f %.1fv%.1fa%.1f %.1f 0 0 %d %.1f %.1fh%.1fa%.1f %.1f 0 0 %d %.1f %.1fv%.1fz" fill="var(--c-%s)">'
        .. "<title>%s</title></path>",
        x, baseY, direction * (size - radius), radius, radius, sweep, radius, direction * radius, width - 2 * radius,
        radius, radius, sweep, radius, -direction * radius, -direction * (size - radius), color, HtmlPage.escape(title))
end

--- Writes the names of the months and, below, the years they belong to.
local function addMonthLabels(parts, months, band, y)
    local firstOfYear = 1
    for i, month in ipairs(months) do
        table.insert(parts, HtmlPage.label(LEFT + (i - 0.5) * band, y + 18, "tick middle", Formatter.monthName(month.month)))
        local nextMonth = months[i + 1]
        if nextMonth == nil or nextMonth.year ~= month.year then
            local x1, x2 = LEFT + (firstOfYear - 1) * band, LEFT + i * band
            table.insert(parts, HtmlPage.horizontalLine(x1 + 2, x2 - 2, y + 28, "grid"))
            table.insert(parts, HtmlPage.label((x1 + x2) / 2, y + 42, "tick middle", Formatter.format("ao_buch_jahr", month.year)))
            firstOfYear = i + 1
        end
    end
end

--- Draws income, expenses and investments of every month.
function CashBookCharts.drawMonths(months)
    local height, top, bottom = 300, 16, 46
    local plotHeight = height - top - bottom
    local maxValue = 0
    for _, month in ipairs(months) do
        maxValue = math.max(maxValue, month.income, month.expense, month.investment)
    end
    local step = getAxisStep(maxValue, 4)
    local limit = math.max(1, math.ceil(maxValue / step)) * step
    local baseY = top + plotHeight

    local parts = {}
    for value = 0, limit + step / 2, step do
        local y = baseY - value / limit * plotHeight
        table.insert(parts, HtmlPage.horizontalLine(LEFT, WIDTH - RIGHT, y, value == 0 and "axis" or "grid"))
        table.insert(parts, HtmlPage.label(LEFT - 10, y + 4, "tick end", shorten(value)))
    end

    local band = (WIDTH - LEFT - RIGHT) / #months
    local width = math.min(24, (band - 8) / 3 - 2)
    for i, month in ipairs(months) do
        local x = LEFT + (i - 0.5) * band - (width * 3 + 4) / 2
        for j, entry in ipairs(CashBookCharts.COLUMNS) do
            local value = month[entry.key]
            local title = string.format("%s, %s: %s", HtmlPage.monthAndYear(month.month, month.year),
                Formatter.text(entry.text), Formatter.money(value))
            table.insert(parts, column(x + (j - 1) * (width + 2), baseY, width, value / limit * plotHeight, entry.color, title))
        end
    end
    addMonthLabels(parts, months, band, baseY)
    return HtmlPage.chart(height, parts)
end

--- Draws what is left of every month.
function CashBookCharts.drawBalances(months)
    local height, top, bottom = 220, 14, 46
    local highest, lowest = 0, 0
    for _, month in ipairs(months) do
        highest = math.max(highest, month.balance)
        lowest = math.min(lowest, month.balance)
    end
    local step = getAxisStep(math.max(highest, -lowest), 2)
    local numAbove, numBelow = math.ceil(highest / step), math.ceil(-lowest / step)
    local scale = (height - top - bottom) / (math.max(1, numAbove + numBelow) * step)
    local zeroY = top + numAbove * step * scale

    local parts = {}
    for i = -numBelow, numAbove do
        local y = zeroY - i * step * scale
        table.insert(parts, HtmlPage.horizontalLine(LEFT, WIDTH - RIGHT, y, i == 0 and "axis" or "grid"))
        table.insert(parts, HtmlPage.label(LEFT - 10, y + 4, "tick end", shorten(i * step)))
    end
    local band = (WIDTH - LEFT - RIGHT) / #months
    local width = math.min(24, band - 8)
    for i, month in ipairs(months) do
        local title = HtmlPage.monthAndYear(month.month, month.year) .. ": " .. Formatter.signedMoney(month.balance)
        table.insert(parts, column(LEFT + (i - 0.5) * band - width / 2, zeroY, width, month.balance * scale,
            month.balance >= 0 and "1" or "negative", title))
    end
    addMonthLabels(parts, months, band, height - bottom)
    return HtmlPage.chart(height, parts)
end

--- Draws one bar per group. entries is a list of { name, amount, color }, the largest first.
function CashBookCharts.drawRanking(entries)
    if #entries == 0 then
        return ""
    end
    local rowHeight, thickness, labelWidth, valueWidth = 30, 18, 230, 150
    local total = 0
    for _, entry in ipairs(entries) do
        total = total + math.abs(entry.amount)
    end
    local largest = math.max(1, math.abs(entries[1].amount))

    local parts = {}
    for i, entry in ipairs(entries) do
        local amount = math.abs(entry.amount)
        local y = 4 + (i - 1) * rowHeight
        local width = math.max(0.5, amount / largest * (WIDTH - labelWidth - valueWidth))
        local value = string.format("%s  (%s)", Formatter.money(amount), Formatter.percent(amount / math.max(1, total), 0))
        table.insert(parts, HtmlPage.label(labelWidth - 12, y + thickness / 2 + 4, "name", entry.name))
        table.insert(parts, HtmlPage.bar(labelWidth, y, width, thickness, entry.color, entry.name .. ": " .. value, true))
        table.insert(parts, HtmlPage.label(labelWidth + width + 10, y + thickness / 2 + 4, "value", value))
    end
    return HtmlPage.chart(8 + rowHeight * #entries, parts)
end

--- Keeps the drawing small, a line can not show more points than it has pixels.
local function thinOut(points)
    if #points <= MAX_POINTS then
        return points
    end
    local result = {}
    for i = 0, MAX_POINTS - 1 do
        table.insert(result, points[1 + math.floor(i * (#points - 1) / (MAX_POINTS - 1) + 0.5)])
    end
    return result
end

--- Draws the balance of the account. points is a list of { title, value }.
function CashBookCharts.drawAccount(points)
    if #points < 2 then
        return ""
    end
    points = thinOut(points)
    local height, top, bottom, right = 240, 16, 40, 70
    local plotHeight, plotWidth = height - top - bottom, WIDTH - LEFT - right
    local highest, lowest = 0, 0
    for _, point in ipairs(points) do
        highest = math.max(highest, point.value)
        lowest = math.min(lowest, point.value)
    end
    local step = getAxisStep(highest - lowest, 4)
    local first, last = math.floor(lowest / step), math.max(1, math.ceil(highest / step))

    local function getY(value)
        return top + plotHeight * (1 - (value / step - first) / (last - first))
    end
    local parts = {}
    for i = first, last do
        table.insert(parts, HtmlPage.horizontalLine(LEFT, WIDTH - right, getY(i * step), i == 0 and "axis" or "grid"))
        table.insert(parts, HtmlPage.label(LEFT - 10, getY(i * step) + 4, "tick end", shorten(i * step)))
    end

    local path, circles = {}, {}
    local labelStep = math.max(1, math.floor(#points / NUM_POINT_LABELS))
    for i, point in ipairs(points) do
        local x, y = LEFT + (i - 1) / (#points - 1) * plotWidth, getY(point.value)
        table.insert(path, string.format("%s%.1f %.1f", i == 1 and "M" or "L", x, y))
        if i % labelStep == 0 then
            table.insert(circles, string.format('<circle cx="%.1f" cy="%.1f" r="9" fill="transparent"><title>%s</title></circle>',
                x, y, HtmlPage.escape(point.title .. ": " .. Formatter.money(point.value))))
        end
    end
    local lastPoint = points[#points]
    table.insert(parts, '<path d="' .. table.concat(path) .. '" class="line"/>' .. table.concat(circles))
    table.insert(parts, string.format('<circle cx="%.1f" cy="%.1f" r="5" class="point"/>', WIDTH - right, getY(lastPoint.value)))
    table.insert(parts, HtmlPage.label(WIDTH - right + 10, getY(lastPoint.value) + 4, "value", shorten(lastPoint.value)))
    table.insert(parts, HtmlPage.label(LEFT, height - bottom + 20, "tick", points[1].title))
    table.insert(parts, HtmlPage.label(WIDTH - right, height - bottom + 20, "tick end", lastPoint.title))
    return HtmlPage.chart(height, parts)
end
