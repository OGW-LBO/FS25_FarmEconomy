-- Calendar of the savegame. The messages of the game only wake the clock up, the modules
-- are called from the update of the mod, always in the same order.

GameClock = {}

GameClock.MONTHS_PER_YEAR = 12

GameClock.lastDay = nil
GameClock.lastPeriod = nil

local isPending = false

local function getEnvironment()
    return g_currentMission.environment
end

--- Returns the running number of the current day.
function GameClock.getDay()
    return getEnvironment().currentMonotonicDay
end

function GameClock.getPeriod()
    return getEnvironment().currentPeriod
end

function GameClock.getYear()
    return getEnvironment().currentYear
end

function GameClock.getDaysPerPeriod()
    return math.max(1, getEnvironment().daysPerPeriod or 1)
end

function GameClock.getDayInPeriod()
    local environment = getEnvironment()
    return environment:getDayInPeriodFromDay(environment.currentMonotonicDay)
end

--- Returns the days until the next month starts.
function GameClock.getDaysToNextPeriod()
    return math.max(1, GameClock.getDaysPerPeriod() - GameClock.getDayInPeriod() + 1)
end

function GameClock.getTimeText()
    local environment = getEnvironment()
    return string.format("%02d:%02d", environment.currentHour, environment.currentMinute)
end

--- Returns one number per month that grows with time.
function GameClock.getMonthKey(year, period)
    return year * 100 + period
end

--- Starts the clock. A saved period that differs from the current one is caught up once.
function GameClock.start(savedPeriod)
    GameClock.lastDay = GameClock.getDay()
    GameClock.lastPeriod = GameClock.getPeriod()
    isPending = false
    if savedPeriod ~= nil and savedPeriod > 0 and savedPeriod ~= GameClock.lastPeriod then
        GameClock.lastPeriod = savedPeriod
        isPending = true
    end
    g_messageCenter:subscribe(MessageType.DAY_CHANGED, GameClock.wakeUp, GameClock)
    g_messageCenter:subscribe(MessageType.PERIOD_CHANGED, GameClock.wakeUp, GameClock)
end

function GameClock:wakeUp()
    isPending = true
end

--- Returns whether a new day and a new month have begun since the last call.
function GameClock.poll()
    if not isPending then
        return false, false
    end
    isPending = false

    local day, period = GameClock.getDay(), GameClock.getPeriod()
    local isNewDay = day ~= GameClock.lastDay
    local isNewPeriod = period ~= GameClock.lastPeriod
    GameClock.lastDay, GameClock.lastPeriod = day, period
    return isNewDay, isNewPeriod
end

function GameClock.stop()
    g_messageCenter:unsubscribeAll(GameClock)
    GameClock.lastDay, GameClock.lastPeriod = nil, nil
    isPending = false
end
