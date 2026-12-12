-- Carries one month of the cash book to a player.

CashBookEvent = {}
local CashBookEvent_mt = Class(CashBookEvent, Event)

InitEventClass(CashBookEvent, "CashBookEvent")

function CashBookEvent.emptyNew()
    return Event.new(CashBookEvent_mt)
end

function CashBookEvent.new(packet)
    local self = CashBookEvent.emptyNew()
    self.packet = packet
    return self
end

local function getCategoryIndex(category)
    for i, name in ipairs(CashBook.OWN_CATEGORIES) do
        if name == category then
            return i
        end
    end
    return 0
end

local function writeRow(streamId, row)
    streamWriteUInt8(streamId, row.day)
    streamWriteString(streamId, row.time)
    streamWriteUInt8(streamId, ReportGroups.getIndex(row.group) or 0)
    streamWriteUInt8(streamId, getCategoryIndex(row.category))
    streamWriteFloat32(streamId, row.amount)
    streamWriteBool(streamId, row.isSum)
    streamWriteString(streamId, row.vehicle or "")
end

local function readRow(streamId)
    local row = {}
    row.day = streamReadUInt8(streamId)
    row.time = streamReadString(streamId)
    row.group = ReportGroups.IDS[streamReadUInt8(streamId)] or ""
    row.category = CashBook.OWN_CATEGORIES[streamReadUInt8(streamId)] or ""
    row.amount = streamReadFloat32(streamId)
    row.isSum = streamReadBool(streamId)
    local vehicle = streamReadString(streamId)
    row.vehicle = vehicle ~= "" and vehicle or nil
    return row
end

function CashBookEvent:writeStream(streamId, connection)
    local packet = self.packet
    streamWriteUInt8(streamId, packet.farmId)
    streamWriteUInt8(streamId, #packet.months)
    for _, month in ipairs(packet.months) do
        streamWriteInt32(streamId, month.key)
        for i in ipairs(ReportGroups.IDS) do
            streamWriteFloat32(streamId, month.values[i])
        end
    end
    streamWriteInt32(streamId, packet.monthKey)
    streamWriteInt32(streamId, packet.numRows)
    streamWriteUInt16(streamId, #packet.rows)
    for _, row in ipairs(packet.rows) do
        writeRow(streamId, row)
    end
end

function CashBookEvent:readStream(streamId, connection)
    local packet = { months = {}, rows = {} }
    packet.farmId = streamReadUInt8(streamId)
    for i = 1, streamReadUInt8(streamId) do
        local key = streamReadInt32(streamId)
        local month = { key = key, year = math.floor(key / 100), month = key % 100, values = {} }
        for j in ipairs(ReportGroups.IDS) do
            month.values[j] = streamReadFloat32(streamId)
        end
        packet.months[i] = month
    end
    packet.monthKey = streamReadInt32(streamId)
    packet.numRows = streamReadInt32(streamId)
    for i = 1, streamReadUInt16(streamId) do
        packet.rows[i] = readRow(streamId)
    end
    self.packet = packet
    self:run(connection)
end

function CashBookEvent:run(connection)
    if connection:getIsServer() then
        FarmDataRequest.receive(FarmDataRequest.CASH_BOOK, self.packet)
    end
end
