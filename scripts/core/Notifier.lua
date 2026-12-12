-- Short messages in the corner of the screen. The server sends the key of the text and the
-- values, so every player reads them in the own language.

Notifier = {}

Notifier.DURATION_MS = 8000

--- Kinds of values, the number is also the one in the network stream.
Notifier.MONEY = 1
Notifier.FACTOR = 2
Notifier.DECIMAL = 3
Notifier.COUNT = 4
Notifier.STRING = 5
Notifier.KEY = 6

local FORMATS = {
    [Notifier.MONEY] = Formatter.money,
    [Notifier.FACTOR] = function(value) return Formatter.number(value, 2) end,
    [Notifier.DECIMAL] = function(value) return Formatter.number(value, 1) end,
    [Notifier.COUNT] = function(value) return Formatter.number(value, 0) end,
    [Notifier.STRING] = tostring,
    [Notifier.KEY] = Formatter.text,
}

function Notifier.isText(kind)
    return kind == Notifier.STRING or kind == Notifier.KEY
end

--- Builds the text. values is a list of { kind, value }.
function Notifier.getMessage(key, values)
    local texts = {}
    for i, value in ipairs(values) do
        texts[i] = FORMATS[value[1]](value[2])
    end
    return string.format(Formatter.text(key), unpack(texts))
end

--- Shows a message on this computer.
function Notifier.show(key, values)
    if FarmAccess.hasDisplay() then
        g_currentMission.hud:addSideNotification(FSBaseMission.INGAME_NOTIFICATION_INFO,
            Notifier.getMessage(key, values or {}), Notifier.DURATION_MS)
    end
end

--- Sends a message from the server to the players of a farm. farmId nil reaches everybody.
function Notifier.send(farmId, key, values)
    values = values or {}
    if farmId == nil or farmId == FarmAccess.getLocalFarmId() then
        Notifier.show(key, values)
    end
    FarmAccess.forEachConnection(farmId, function(connection)
        connection:sendEvent(NotificationEvent.new(key, values))
    end)
end
