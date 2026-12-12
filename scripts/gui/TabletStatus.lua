-- The line at the top of the farm computer: farm, clock, reception and battery.

TabletStatus = {}

--- Distance in meters to the next building of the farm for every bar of the reception.
local SIGNAL_DISTANCES = { 60, 200, 500, 1200 }
local SIGNAL_INTERVAL_MS = 5000

local BATTERY_LOSS_PER_HOUR = 3.4
local BATTERY_MIN, BATTERY_LOW, BATTERY_MEDIUM = 9, 20, 45

local COLOR = TabletView.COLOR

--- Returns the number of bars, the next building of the own farm counts as the mast.
local function getSignal()
    local playerX, _, playerZ = g_localPlayer:getPosition()
    local farmId = FarmAccess.getLocalFarmId()
    local nearest = nil
    for _, placeable in ipairs(g_currentMission.placeableSystem.placeables) do
        if placeable.rootNode ~= nil and placeable:getOwnerFarmId() == farmId then
            local x, _, z = getWorldTranslation(placeable.rootNode)
            local distance = MathUtil.vector2Length(x - playerX, z - playerZ)
            nearest = math.min(nearest or distance, distance)
        end
    end
    for i, distance in ipairs(SIGNAL_DISTANCES) do
        if nearest == nil or nearest <= distance then
            return #SIGNAL_DISTANCES - i + 1
        end
    end
    return 1
end

--- The battery is full at midnight and nearly empty in the evening.
local function getBattery()
    local environment = g_currentMission.environment
    local hours = environment.currentHour + environment.currentMinute / 60
    return math.max(BATTERY_MIN, Formatter.round(100 - hours * BATTERY_LOSS_PER_HOUR))
end

local function getBatteryColor(charge)
    if charge <= BATTERY_LOW then
        return COLOR.bad
    end
    return charge <= BATTERY_MEDIUM and COLOR.medium or COLOR.good
end

local function getFarmText(tablet)
    if tablet.farmId == nil then
        return tablet:canChooseFarm() and Formatter.text("ao_pc_hofKeiner") or ""
    end
    local name = FarmAccess.getFarmName(tablet.farmId)
    return tablet:canChooseFarm() and Formatter.format("ao_pc_hofWahl", name) or name
end

function TabletStatus.fill(tablet)
    if tablet.signal == nil or g_time - tablet.signalTime >= SIGNAL_INTERVAL_MS then
        tablet.signal, tablet.signalTime = getSignal(), g_time
    end
    for i = 1, #SIGNAL_DISTANCES do
        TabletView.setColor(tablet["signalBar" .. i], i <= tablet.signal and COLOR.signalOn or COLOR.signalOff)
    end

    local charge = getBattery()
    TabletView.setText(tablet.batteryText, string.format("%d %%", charge), COLOR.grey)
    TabletView.setBarWidth(tablet.batteryBar, charge / 100)
    TabletView.setColor(tablet.batteryBar, getBatteryColor(charge))

    tablet.farmButton:setVisible(tablet:canChooseFarm())
    TabletView.setText(tablet.farmText, getFarmText(tablet))
    TabletView.setText(tablet.clockText, Formatter.format("ao_pc_uhr", GameClock.getDayInPeriod(),
        Formatter.monthName(GameClock.getPeriod()), GameClock.getYear(), GameClock.getTimeText()))
end
