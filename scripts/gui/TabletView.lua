-- Helpers for the pages of the farm computer: colors, texts, bars and the scroll bar.

TabletView = {}

TabletView.COLOR = {
    income = { 0.165, 0.471, 0.839, 1 },
    expense = { 0.922, 0.408, 0.204, 1 },
    investment = { 0.106, 0.686, 0.478, 1 },
    credit = { 0.384, 0.314, 0.839, 1 },
    bad = { 0.890, 0.286, 0.282, 1 },
    medium = { 0.95, 0.78, 0.25, 1 },
    good = { 0.45, 0.80, 0.30, 1 },
    grey = { 0.62, 0.62, 0.62, 1 },
    white = { 1, 1, 1, 1 },
    accent = { 0.376, 0.659, 0.290, 1 },
    signalOff = { 1, 1, 1, 0.18 },
    signalOn = { 0.88, 0.92, 0.96, 1 },
}

--- Bars below this share of their full size are not drawn.
local MIN_WIDTH_SHARE = 0.004
local MIN_HEIGHT_SHARE = 0.01
local MIN_THUMB_SHARE = 0.08

local function clampShare(value)
    return math.min(math.max(value, 0), 1)
end

--- Sets a text and its color. Colors of Farm Overview have no alpha value.
function TabletView.setText(element, text, color)
    element:setText(text)
    if color ~= nil then
        element:setTextColor(color[1], color[2], color[3], color[4] or 1)
    end
end

function TabletView.setColor(element, color)
    element:setImageColor(nil, color[1], color[2], color[3], color[4] or 1)
end

--- Returns the size and the position an element has in the XML file.
local function getLayout(element)
    if element.tabletLayout == nil then
        element.tabletLayout = { x = element.position[1], y = element.position[2], width = element.size[1], height = element.size[2] }
    end
    return element.tabletLayout
end

--- Shows a part of a horizontal bar and returns its width.
function TabletView.setBarWidth(element, share)
    local layout = getLayout(element)
    share = clampShare(share)
    element:setVisible(share >= MIN_WIDTH_SHARE)
    if share < MIN_WIDTH_SHARE then
        return 0
    end
    element:setSize(layout.width * share, layout.height)
    return layout.width * share
end

--- Shows a part of a vertical bar, it grows from the bottom.
function TabletView.setBarHeight(element, share)
    local layout = getLayout(element)
    share = clampShare(share)
    element:setVisible(share >= MIN_HEIGHT_SHARE)
    element:setSize(layout.width, layout.height * share)
    element:setPosition(layout.x, layout.y - layout.height * (1 - share))
end

--- Moves an element to the right of its place in the XML file.
function TabletView.setOffset(element, offset)
    local layout = getLayout(element)
    element:setPosition(layout.x + offset, layout.y)
end

function TabletView.setOptions(element, texts, state)
    if #texts == 0 then
        texts = { "-" }
    end
    element:setTexts(texts)
    element:setState(math.min(math.max(state, 1), #texts))
end

--- Returns the translated texts of a list of keys.
function TabletView.getTexts(keys)
    local texts = {}
    for i, key in ipairs(keys) do
        texts[i] = Formatter.text(key)
    end
    return texts
end

--- Keeps the first visible row of a list within its limits.
function TabletView.limitStart(start, numRows, numVisible)
    return math.max(0, math.min(start, numRows - numVisible))
end

--- Updates the scroll bar whose elements begin with the prefix.
function TabletView.updateScrollBar(tablet, prefix, start, numRows, numVisible)
    local isNeeded = numRows > numVisible
    for _, part in ipairs({ "Track", "Thumb", "Up", "Down", "UpButton", "DownButton" }) do
        tablet[prefix .. part]:setVisible(isNeeded)
    end
    if not isNeeded then
        return
    end
    local thumb = tablet[prefix .. "Thumb"]
    local layout = getLayout(thumb)
    local height = layout.height * math.max(numVisible / numRows, MIN_THUMB_SHARE)
    thumb:setSize(layout.width, height)
    thumb:setPosition(layout.x, layout.y - (layout.height - height) * start / (numRows - numVisible))
end

--- Returns when the next month begins as text.
function TabletView.getNextMonthText()
    local days = GameClock.getDaysToNextPeriod()
    if days == 0 then
        return Formatter.text("ao_pc_heuteNacht")
    elseif days == 1 then
        return Formatter.text("ao_pc_morgenNacht")
    end
    return Formatter.format("ao_pc_inTagen", days)
end

--- Returns income, expenses and investments of a year or of one of its months.
function TabletView.getSums(packet, year, month)
    local sums = { income = 0, expense = 0, investment = 0, credit = 0, isFound = false }
    for _, entry in ipairs(packet ~= nil and packet.months or {}) do
        if entry.year == year and (month == nil or entry.month == month) then
            sums.isFound = true
            for i, id in ipairs(ReportGroups.IDS) do
                local kind = ReportGroups.getKind(id, entry.values[i])
                sums[kind] = sums[kind] + entry.values[i]
            end
        end
    end
    sums.expense, sums.investment = math.abs(sums.expense), math.abs(sums.investment)
    return sums
end

--- Returns what will be taken at the next change of the month.
function TabletView.getDueCharges(charges)
    return charges.landNext + (charges.fleetMonthsToBill <= 1 and charges.fleetNext or 0)
end
