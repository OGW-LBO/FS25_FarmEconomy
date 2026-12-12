-- Vehicle specialization. Knows the operating time at the last bill and shows the tax in the
-- info box of the vehicle.

FleetTaxInfo = {}

function FleetTaxInfo.prerequisitesPresent(specializations)
    return true
end

function FleetTaxInfo.registerEventListeners(vehicleType)
    SpecializationUtil.registerEventListener(vehicleType, "onLoad", FleetTaxInfo)
    SpecializationUtil.registerEventListener(vehicleType, "onReadStream", FleetTaxInfo)
    SpecializationUtil.registerEventListener(vehicleType, "onWriteStream", FleetTaxInfo)
    SpecializationUtil.registerEventListener(vehicleType, "onReadUpdateStream", FleetTaxInfo)
    SpecializationUtil.registerEventListener(vehicleType, "onWriteUpdateStream", FleetTaxInfo)
end

function FleetTaxInfo.registerOverwrittenFunctions(vehicleType)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "showInfo", FleetTaxInfo.showInfo)
end

function FleetTaxInfo:onLoad(savegame)
    self.fleetTaxInfo = { dirtyFlag = self:getNextDirtyFlag(), billedTime = nil }
    if self.isServer and savegame ~= nil then
        self.fleetTaxInfo.billedTime = FleetTaxBilling.takeSavedTime(self:getUniqueId())
    end
end

--- Returns the operating time at the last bill in milliseconds, or nil.
function FleetTaxInfo.getBilledTime(vehicle)
    return vehicle.fleetTaxInfo ~= nil and vehicle.fleetTaxInfo.billedTime or nil
end

--- Remembers the operating time of a bill and sends it to the clients.
function FleetTaxInfo.setBilledTime(vehicle, time)
    local info = vehicle.fleetTaxInfo
    if info ~= nil then
        info.billedTime = time
        vehicle:raiseDirtyFlags(info.dirtyFlag)
    end
end

local function writeTime(streamId, info)
    if streamWriteBool(streamId, info.billedTime ~= nil) then
        streamWriteFloat32(streamId, info.billedTime)
    end
end

local function readTime(streamId, info)
    info.billedTime = streamReadBool(streamId) and streamReadFloat32(streamId) or nil
end

function FleetTaxInfo:onWriteStream(streamId, connection)
    writeTime(streamId, self.fleetTaxInfo)
end

function FleetTaxInfo:onReadStream(streamId, connection)
    readTime(streamId, self.fleetTaxInfo)
end

function FleetTaxInfo:onWriteUpdateStream(streamId, connection, dirtyMask)
    if not connection:getIsServer() then
        if streamWriteBool(streamId, bit32.band(dirtyMask, self.fleetTaxInfo.dirtyFlag) ~= 0) then
            writeTime(streamId, self.fleetTaxInfo)
        end
    end
end

function FleetTaxInfo:onReadUpdateStream(streamId, timestamp, connection)
    if connection:getIsServer() and streamReadBool(streamId) then
        readTime(streamId, self.fleetTaxInfo)
    end
end

function FleetTaxInfo:showInfo(superFunc, box)
    superFunc(self, box)
    local settings = EconomySettings.fleet
    if not settings.enabled or not settings.showInInfoBox or not FleetTax.isTaxable(self) then
        return
    end
    local perMonth = FleetTax.getMonthlyCosts(self)
    if settings.billingMode == FleetTax.BILLING_YEARLY then
        box:addLine(Formatter.text("fs_infoLabel"), Formatter.format("fs_perYear", Formatter.money(perMonth * GameClock.MONTHS_PER_YEAR)))
    else
        box:addLine(Formatter.text("fs_infoLabel"), Formatter.format("fs_perMonth", Formatter.money(perMonth)))
    end
end
