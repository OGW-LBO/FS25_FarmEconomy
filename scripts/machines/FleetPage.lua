-- Builds the page of the fleet export for the browser.

FleetPage = {}

local MAX_BARS = 15
local MIN_HOURS = 1
local MAX_NAME_LENGTH = 30

--- Parts of the costs with text and color, in the order of the stacked bar.
local COSTS = {
    { key = "depreciation", text = "ao_fp_sWert", color = "1" },
    { key = "repair", text = "ao_fp_sRep", color = "2" },
    { key = "fuelCosts", text = "ao_fp_sSprit", color = "3" },
    { key = "fleetTax", text = "ao_fp_sUnterhalt", color = "4" },
    { key = "leasing", text = "ao_fp_sLeasing", color = "5" },
}

local TABLE_HEADERS = { "ao_fp_spName", "ao_fp_spKat", "ao_fp_spStatus", "ao_fp_spAlter", "ao_fp_spStunden", "ao_fp_spKauf",
    "ao_fp_spZeit", "ao_fp_spZustand", "ao_fp_spRep", "ao_fp_spKostenJahr", "ao_fp_spJeStunde", "ao_fp_spKostenGesamt" }
local NUM_HEADERS_WITHOUT_COSTS = 9

local text, money = Formatter.text, Formatter.money

local function getCosts(row, period)
    for _, costs in ipairs(row.costs) do
        if costs.period == period then
            return costs
        end
    end
    return nil
end

local function getCategoryTitle(name)
    local category = g_storeManager:getCategoryByName(name)
    return category ~= nil and category.title or name
end

local function getCostsPerHour(costs)
    return costs ~= nil and costs.hours >= MIN_HOURS and costs.costsPerHour or nil
end

local function shortenName(name)
    if utf8Strlen(name) > MAX_NAME_LENGTH then
        return utf8Substr(name, 0, MAX_NAME_LENGTH - 1) .. "..."
    end
    return name
end

--- Draws the costs of one machine as a stacked bar.
local function addBar(parts, row, costs, scale, x, y, height)
    local last = nil
    for _, kind in ipairs(COSTS) do
        last = costs[kind.key] > 0 and kind or last
    end
    for _, kind in ipairs(COSTS) do
        local value = costs[kind.key]
        if value > 0 then
            local width = math.max(value * scale, 4)
            table.insert(parts, HtmlPage.bar(x, y, kind == last and width or width - 2, height, kind.color,
                string.format("%s: %s %s", row.name, text(kind.text), money(value)), kind == last))
            x = x + width
        end
    end
    return x
end

local function drawCosts(rows)
    local sorted = {}
    for _, row in ipairs(rows) do
        local costs = getCosts(row, MachineReport.YEAR)
        if costs ~= nil and costs.sum > 0.5 then
            table.insert(sorted, { row = row, costs = costs })
        end
    end
    if #sorted == 0 then
        return "", 0
    end
    table.sort(sorted, function(a, b) return a.costs.sum > b.costs.sum end)

    local rowHeight, thickness, labelWidth, valueWidth = 30, 16, 230, 170
    local scale = (HtmlPage.WIDTH - labelWidth - valueWidth) / sorted[1].costs.sum
    local count = math.min(MAX_BARS, #sorted)
    local parts = {}
    for i = 1, count do
        local row, costs = sorted[i].row, sorted[i].costs
        local y = 4 + (i - 1) * rowHeight
        table.insert(parts, HtmlPage.label(labelWidth - 12, y + thickness / 2 + 4, "name", shortenName(row.name)))
        local endX = addBar(parts, row, costs, scale, labelWidth, y, thickness)
        local value = money(costs.sum)
        if getCostsPerHour(costs) ~= nil then
            value = value .. "  /  " .. money(costs.costsPerHour) .. text("ao_fp_proStunde")
        end
        table.insert(parts, HtmlPage.label(endX + 10, y + thickness / 2 + 4, "value", value))
    end
    return HtmlPage.chart(8 + count * rowHeight, parts), count
end

local function getCells(row, hasCosts)
    local isLeased = row.status == FleetExportFields.STATUS_LEASED
    local cells = {
        row.name,
        getCategoryTitle(row.category),
        text(isLeased and "ao_fp_geleast" or "ao_fp_eigen"),
        Formatter.format("ao_fp_monate", Formatter.number(row.age)),
        Formatter.number(row.hours, 1),
        money(row.price),
        isLeased and "-" or money(row.value),
        Formatter.percent(row.condition / 100, 0),
        Formatter.number(row.numRepairs),
    }
    if hasCosts then
        local year, total = getCosts(row, MachineReport.YEAR), getCosts(row, MachineReport.TOTAL)
        local perHour = getCostsPerHour(year)
        table.insert(cells, year ~= nil and money(year.sum) or "-")
        table.insert(cells, perHour ~= nil and money(perHour) or "-")
        table.insert(cells, total ~= nil and money(total.sum) or "-")
    end
    return cells
end

local function getSums(rows)
    local sums = { hours = 0, price = 0, value = 0, year = 0, total = 0, numLeased = 0, hasCosts = false }
    for _, row in ipairs(rows) do
        local year, total = getCosts(row, MachineReport.YEAR), getCosts(row, MachineReport.TOTAL)
        sums.hours, sums.price, sums.value = sums.hours + row.hours, sums.price + row.price, sums.value + row.value
        sums.year = sums.year + (year ~= nil and year.sum or 0)
        sums.total = sums.total + (total ~= nil and total.sum or 0)
        sums.numLeased = sums.numLeased + (row.status == FleetExportFields.STATUS_LEASED and 1 or 0)
        sums.hasCosts = sums.hasCosts or #row.costs > 0
    end
    return sums
end

local function getTable(rows, sums)
    if #rows == 0 then
        return '<p class="hint">' .. HtmlPage.text("ao_fp_leer") .. "</p>"
    end
    local headers, cells = {}, {}
    for i = 1, sums.hasCosts and #TABLE_HEADERS or NUM_HEADERS_WITHOUT_COSTS do
        headers[i] = text(TABLE_HEADERS[i])
    end
    for i, row in ipairs(rows) do
        cells[i] = getCells(row, sums.hasCosts)
    end
    local total = { text("ao_fp_summe"), "", "", "", Formatter.number(sums.hours, 1), money(sums.price), money(sums.value), "", "", isSum = true }
    if sums.hasCosts then
        table.insert(total, money(sums.year))
        table.insert(total, "")
        table.insert(total, money(sums.total))
    end
    table.insert(cells, total)
    return HtmlPage.table(headers, cells, 3)
end

local function getTiles(rows, sums)
    local count = tostring(#rows)
    if sums.numLeased > 0 then
        count = string.format("%s (%s)", count, Formatter.format("ao_fp_kGeleast", sums.numLeased))
    end
    local tiles = {
        HtmlPage.tile(text("ao_fp_kZeitwert"), money(sums.value), nil, true),
        HtmlPage.tile(text("ao_fp_kKauf"), money(sums.price)),
        HtmlPage.tile(text("ao_fp_kAnzahl"), count),
        HtmlPage.tile(text("ao_fp_kStunden"), Formatter.number(sums.hours, 0) .. " h"),
    }
    if sums.hasCosts then
        table.insert(tiles, HtmlPage.tile(text("ao_fp_kKostenJahr"), money(sums.year)))
    end
    return '<div class="tiles">' .. table.concat(tiles) .. "</div>"
end

local function getLegend()
    local entries = {}
    for i, kind in ipairs(COSTS) do
        entries[i] = { kind.color, text(kind.text) }
    end
    return HtmlPage.legend(entries)
end

--- Returns the page for a report of the fleet export.
function FleetPage.build(report)
    local sums = getSums(report.rows)
    local chart, numBars = drawCosts(report.rows)
    local blocks = {
        getTiles(report.rows, sums),
        chart ~= "" and HtmlPage.card(text("ao_fp_kosten"), Formatter.format("ao_fp_kostenHin", numBars), getLegend() .. chart) or "",
        HtmlPage.card(text("ao_fp_alle"), text(sums.hasCosts and "ao_fp_alleHin" or "ao_fp_alleHinOhne"), getTable(report.rows, sums)),
    }
    local subtitle = string.format("%s, %s, %s", report.farmName, HtmlPage.monthAndYear(report.month, report.year),
        Formatter.format("ao_fp_tagZeit", report.day, report.time))
    return HtmlPage.build(text("ao_fp_titel"), subtitle, blocks, Formatter.format("ao_fp_fuss", getDate("%d.%m.%Y %H:%M")))
end
