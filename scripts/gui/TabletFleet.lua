-- The machines page of the farm computer: costs of every machine as a sorted list.

TabletFleet = {}

local NUM_ROWS = 10
--- Machines with fewer hours a month count as hardly used.
local FEW_HOURS = 2

local COLOR = TabletView.COLOR
local text, money, format, number = Formatter.text, Formatter.money, Formatter.format, Formatter.number

local PERIOD_TEXTS = { "ao_mk_jahr", "ao_mk_vorjahr", "ao_mk_gesamt" }
local SORT_TEXTS = { "ao_mk_sortEh", "ao_mk_sortSumme", "ao_mk_sortStd", "ao_mk_sortAusl", "ao_mk_sortName" }
local FILTER_TEXTS = { "ao_mk_zeigAlle", "ao_mk_zeigMotor", "ao_mk_zeigGeraete", "ao_mk_zeigLeasing", "ao_mk_zeigKaum" }

--- Parts of the costs in the order of the stacked bar.
local COSTS = {
    { key = "depreciation", text = "ao_mk_lWert", color = { 0.545, 0.361, 0.839, 1 } },
    { key = "repair", text = "ao_mk_lRep", color = { 0.922, 0.533, 0.204, 1 } },
    { key = "fuelCosts", text = "ao_mk_lSprit", color = { 0.165, 0.471, 0.839, 1 } },
    { key = "leasing", text = "ao_mk_dLeasing", color = { 0.141, 0.651, 0.620, 1 } },
    { key = "fleetTax", text = "ao_mk_lFuhrpark", color = { 0.851, 0.678, 0.161, 1 } },
}

local FILTERS = {
    function() return true end,
    function(entry) return entry.hasMotor end,
    function(entry) return not entry.hasMotor end,
    function(entry) return entry.isLeased end,
    function(entry) return entry.hoursPerMonth ~= nil and entry.hoursPerMonth < FEW_HOURS end,
}

--- Sorts by a figure, machines without it come last. Equal ones are sorted by their costs.
local function compareBy(key, isAscending)
    return function(a, b)
        local x, y = a[key], b[key]
        if x == y then
            return a.sum > b.sum
        elseif x == nil or y == nil then
            return x ~= nil
        elseif isAscending then
            return x < y
        end
        return x > y
    end
end

local SORTS = {
    compareBy("costsPerHour"),
    function(a, b) return a.sum > b.sum end,
    compareBy("hours"),
    compareBy("hoursPerMonth", true),
    function(a, b) return string.lower(a.name) < string.lower(b.name) end,
}

function TabletFleet.getConditionColor(condition)
    if condition >= 0.7 then
        return COLOR.good
    end
    return condition >= 0.4 and COLOR.medium or COLOR.bad
end

--- Shows the picture of a machine, machines of other farms may be out of sight on a client.
function TabletFleet.setImage(element, entry)
    local filename = entry ~= nil and entry.vehicle ~= nil and entry.vehicle:getImageFilename() or nil
    element:setVisible(filename ~= nil)
    if filename ~= nil then
        element:setImageFilename(filename)
    end
end

local function getPacket(tablet)
    local packet = MachineReport.packets[tablet.farmId]
    return packet ~= nil and packet.period == tablet.fleet.period and packet or nil
end

local function getEntries(tablet, packet)
    local entries = {}
    for _, entry in ipairs(packet ~= nil and packet.entries or {}) do
        if FILTERS[tablet.fleet.filter](entry) then
            table.insert(entries, entry)
        end
    end
    table.sort(entries, SORTS[tablet.fleet.sort])
    return entries
end

local function fillTiles(tablet, entries)
    local sum, hours, motorCosts, liters, fuelCosts, hectares = 0, 0, 0, 0, 0, 0
    for _, entry in ipairs(entries) do
        sum, liters, fuelCosts = sum + entry.sum, liters + entry.liters, fuelCosts + entry.fuelCosts
        hectares = hectares + entry.ha
        if entry.hasMotor then
            hours, motorCosts = hours + entry.hours, motorCosts + entry.sum
        end
    end
    local tiles = {
        { "ao_mk_kKosten", money(sum), format("ao_mk_kKostenSub", #entries) },
        { "ao_mk_kStunden", number(hours, 1) .. " h", text("ao_mk_kStundenSub") },
        { "ao_mk_kEh", hours > 0.05 and money(motorCosts / hours) or "-", text("ao_mk_kEhSub") },
        { "ao_mk_kSprit", number(liters) .. " l", format("ao_mk_kSpritSub", money(fuelCosts)) },
        { "ao_mk_kFlaeche", number(hectares, 1) .. " ha", hectares > 0.01 and format("ao_mk_kFlaecheSub", money(sum / hectares)) or "" },
    }
    for i, tile in ipairs(tiles) do
        TabletView.setText(tablet["fleetLabel" .. i], text(tile[1]), COLOR.grey)
        TabletView.setText(tablet["fleetValue" .. i], tile[2], COLOR.white)
        TabletView.setText(tablet["fleetSub" .. i], tile[3], COLOR.grey)
    end
end

local function fillCostBar(tablet, index, entry, highest)
    local offset = 0
    for i, cost in ipairs(COSTS) do
        local element = tablet["machineBar" .. index .. "_" .. i]
        TabletView.setColor(element, cost.color)
        TabletView.setOffset(element, offset)
        offset = offset + TabletView.setBarWidth(element, entry ~= nil and entry[cost.key] / highest or 0)
    end
end

local function fillRow(tablet, index, entry, isSelected, highest)
    tablet["machineRow" .. index]:setVisible(entry ~= nil)
    tablet["machineMark" .. index]:setVisible(isSelected)
    tablet["conditionTrack" .. index]:setVisible(entry ~= nil)
    TabletFleet.setImage(tablet["machineImage" .. index], entry)
    fillCostBar(tablet, index, entry, highest)
    TabletView.setBarWidth(tablet["conditionBar" .. index], entry ~= nil and math.max(0.02, entry.condition) or 0)
    if entry == nil then
        for _, prefix in ipairs({ "machineName", "machineHours", "machineSum", "machinePerHour" }) do
            tablet[prefix .. index]:setText("")
        end
        return
    end
    local name = entry.isLeased and format("ao_mk_nameGeleast", entry.name) or entry.name
    TabletView.setText(tablet["machineName" .. index], name, isSelected and COLOR.accent or COLOR.white)
    TabletView.setText(tablet["machineHours" .. index], number(entry.hours, 1), COLOR.white)
    TabletView.setText(tablet["machineSum" .. index], money(entry.sum), COLOR.white)
    TabletView.setText(tablet["machinePerHour" .. index], entry.costsPerHour ~= nil and money(entry.costsPerHour) or "-", COLOR.white)
    TabletView.setColor(tablet["conditionBar" .. index], TabletFleet.getConditionColor(entry.condition))
end

local function getSelected(fleet, entries)
    for _, entry in ipairs(entries) do
        if fleet.selected ~= nil and (entry.vehicle or entry.name) == fleet.selected then
            return entry
        end
    end
    return entries[fleet.start + 1]
end

local function fillRows(tablet, entries)
    local fleet = tablet.fleet
    local selected = getSelected(fleet, entries)
    fleet.selected = selected ~= nil and (selected.vehicle or selected.name) or nil
    local highest = 1
    for _, entry in ipairs(entries) do
        highest = math.max(highest, entry.sum)
    end
    fleet.visible = {}
    for i = 1, NUM_ROWS do
        local entry = entries[fleet.start + i]
        fleet.visible[i] = entry
        fillRow(tablet, i, entry, entry ~= nil and entry == selected, highest)
    end
    return selected
end

local function fillPages(tablet, numEntries)
    local fleet = tablet.fleet
    fleet.start = TabletView.limitStart(fleet.start, numEntries, NUM_ROWS)
    local numPages = math.max(1, math.ceil(numEntries / NUM_ROWS))
    local texts = {}
    for i = 1, numPages do
        texts[i] = format("ao_mk_seiteVon", i, numPages)
    end
    TabletView.setOptions(tablet.fleetPageOption, texts, math.ceil(fleet.start / NUM_ROWS) + 1)
    TabletView.updateScrollBar(tablet, "fleetScroll", fleet.start, numEntries, NUM_ROWS)
end

local function getFooter(packet, numEntries)
    if packet == nil then
        return "ao_pc_laedt"
    elseif not packet.isRecording then
        return "ao_mk_aus"
    end
    return numEntries == 0 and "ao_mk_keineDaten" or "ao_mk_hinweis"
end

function TabletFleet.prepare(tablet)
    TabletView.setOptions(tablet.fleetPeriodOption, TabletView.getTexts(PERIOD_TEXTS), tablet.fleet.period)
    TabletView.setOptions(tablet.fleetSortOption, TabletView.getTexts(SORT_TEXTS), tablet.fleet.sort)
    TabletView.setOptions(tablet.fleetFilterOption, TabletView.getTexts(FILTER_TEXTS), tablet.fleet.filter)
    for i, cost in ipairs(COSTS) do
        TabletView.setColor(tablet["legendColor" .. i], cost.color)
        TabletView.setText(tablet["legendText" .. i], text(cost.text), COLOR.grey)
    end
end

function TabletFleet.request(tablet)
    MachineReport.request(tablet.farmId, tablet.fleet.period)
end

function TabletFleet.scroll(tablet, numRows)
    tablet.fleet.start = tablet.fleet.start + numRows
end

function TabletFleet.fill(tablet)
    local packet = getPacket(tablet)
    local entries = getEntries(tablet, packet)
    fillTiles(tablet, entries)
    fillPages(tablet, #entries)
    TabletMachineDetail.fill(tablet, fillRows(tablet, entries))
    TabletView.setText(tablet.fleetFooter, text(getFooter(packet, #entries)), COLOR.grey)
end

local function choose(tablet, key, value)
    tablet.fleet[key], tablet.fleet.start = value, 0
    tablet:fill()
end

function FarmTablet:onClickFleetPeriod(state)
    self.fleet.period = state
    self:requestData()
    choose(self, "period", state)
end

function FarmTablet:onClickFleetSort(state)
    choose(self, "sort", state)
end

function FarmTablet:onClickFleetFilter(state)
    choose(self, "filter", state)
end

function FarmTablet:onClickFleetPage(state)
    self.fleet.start = (state - 1) * NUM_ROWS
    self:fill()
end

function FarmTablet:onClickMachine(element)
    for i = 1, NUM_ROWS do
        local entry = self.fleet.visible[i]
        if self["machineRow" .. i] == element and entry ~= nil then
            self.fleet.selected = entry.vehicle or entry.name
            self:fill()
            return
        end
    end
end

FarmTablet.registerPage(FarmTablet.FLEET, TabletFleet)
