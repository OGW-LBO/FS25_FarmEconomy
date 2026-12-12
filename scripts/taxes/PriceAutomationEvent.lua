-- Shows clients how far the price automation is.

PriceAutomationEvent = {}
local PriceAutomationEvent_mt = Class(PriceAutomationEvent, Event)

InitEventClass(PriceAutomationEvent, "PriceAutomationEvent")

function PriceAutomationEvent.emptyNew()
    return Event.new(PriceAutomationEvent_mt)
end

function PriceAutomationEvent.new()
    return PriceAutomationEvent.emptyNew()
end

function PriceAutomationEvent:writeStream(streamId, connection)
    streamWriteUInt8(streamId, PriceAutomation.numPeriods)
    streamWriteFloat32(streamId, PriceAutomation.lastResult)
    streamWriteFloat32(streamId, PriceAutomation.lastFactor)
end

function PriceAutomationEvent:readStream(streamId, connection)
    self.numPeriods = streamReadUInt8(streamId)
    self.lastResult = streamReadFloat32(streamId)
    self.lastFactor = streamReadFloat32(streamId)
    self:run(connection)
end

function PriceAutomationEvent:run(connection)
    if connection:getIsServer() then
        PriceAutomation.numPeriods = self.numPeriods
        PriceAutomation.lastResult = self.lastResult
        PriceAutomation.lastFactor = self.lastFactor
    end
end
