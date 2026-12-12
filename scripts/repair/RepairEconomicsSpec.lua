-- Vehicle specialization. Counts the repairs of a machine and applies the factors of the
-- repair economics.

RepairEconomicsSpec = {}

RepairEconomicsSpec.NAME = g_currentModName .. ".reparaturOekonomie"

local CHECK_INTERVAL_MS = 5000
local COUNT_NUM_BITS = 16
local MAX_COUNT = 2 ^ COUNT_NUM_BITS - 1

--- Texts by the level of the rating.
local MESSAGES = { "ro_meldungWarnung", "ro_meldungKritisch" }
local HINTS = { "ro_teuer", "ro_unwirtschaftlich" }

function RepairEconomicsSpec.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(Wearable, specializations)
end

function RepairEconomicsSpec.initSpecialization()
    local schema = Vehicle.xmlSchemaSavegame
    local key = "vehicles.vehicle(?)." .. RepairEconomicsSpec.NAME
    schema:register(XMLValueType.FLOAT, key .. "#anzahlReparaturen", "Number of paid repairs", 0)
    schema:register(XMLValueType.FLOAT, key .. "#kostenGesamt", "Costs of all repairs", 0)
end

function RepairEconomicsSpec.registerEventListeners(vehicleType)
    SpecializationUtil.registerEventListener(vehicleType, "onPreLoad", RepairEconomicsSpec)
    SpecializationUtil.registerEventListener(vehicleType, "onReadStream", RepairEconomicsSpec)
    SpecializationUtil.registerEventListener(vehicleType, "onWriteStream", RepairEconomicsSpec)
    SpecializationUtil.registerEventListener(vehicleType, "onUpdateTick", RepairEconomicsSpec)
end

function RepairEconomicsSpec.registerOverwrittenFunctions(vehicleType)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getRepairPrice", RepairEconomicsSpec.getRepairPrice)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getRepaintPrice", RepairEconomicsSpec.getRepaintPrice)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "repairVehicle", RepairEconomicsSpec.repairVehicle)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "updateDamageAmount", RepairEconomicsSpec.updateDamageAmount)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getWearMultiplier", RepairEconomicsSpec.getWearMultiplier)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "showInfo", RepairEconomicsSpec.showInfo)
end

function RepairEconomicsSpec:onPreLoad(savegame)
    self.repairHistory = { numRepairs = 0, totalCosts = 0, warnedLevel = RepairEconomics.LEVEL_OK, timer = 0 }
    if savegame ~= nil then
        local key = savegame.key .. "." .. RepairEconomicsSpec.NAME
        self.repairHistory.numRepairs = savegame.xmlFile:getValue(key .. "#anzahlReparaturen", 0)
        self.repairHistory.totalCosts = savegame.xmlFile:getValue(key .. "#kostenGesamt", 0)
    end
end

function RepairEconomicsSpec:saveToXMLFile(xmlFile, key, usedModNames)
    xmlFile:setValue(key .. "#anzahlReparaturen", self.repairHistory.numRepairs)
    xmlFile:setValue(key .. "#kostenGesamt", self.repairHistory.totalCosts)
end

function RepairEconomicsSpec:onWriteStream(streamId, connection)
    streamWriteUIntN(streamId, math.min(self.repairHistory.numRepairs, MAX_COUNT), COUNT_NUM_BITS)
    streamWriteFloat32(streamId, self.repairHistory.totalCosts)
end

function RepairEconomicsSpec:onReadStream(streamId, connection)
    self.repairHistory.numRepairs = streamReadUIntN(streamId, COUNT_NUM_BITS)
    self.repairHistory.totalCosts = streamReadFloat32(streamId)
end

function RepairEconomicsSpec:getRepairPrice(superFunc)
    return superFunc(self) * RepairEconomics.getRepairPriceFactor(self)
end

function RepairEconomicsSpec:getRepaintPrice(superFunc)
    return superFunc(self) * EconomySettings.repair.baseFactorRepaint
end

--- Runs on the server and on clients, so the history stays the same everywhere.
function RepairEconomicsSpec:repairVehicle(superFunc, atSellingPoint, ...)
    local price = self:getRepairPrice()
    superFunc(self, atSellingPoint, ...)
    if atSellingPoint == true or price <= 0 then
        return
    end
    self.repairHistory.numRepairs = self.repairHistory.numRepairs + 1
    self.repairHistory.totalCosts = self.repairHistory.totalCosts + price
    self.repairHistory.warnedLevel = RepairEconomics.LEVEL_OK
    if self.isServer then
        MachineAccounts.bookCost(self, MachineAccounts.REPAIR, price)
    end
end

function RepairEconomicsSpec:updateDamageAmount(superFunc, dt)
    return superFunc(self, dt) * RepairEconomics.getDamageFactor(self)
end

function RepairEconomicsSpec:getWearMultiplier(superFunc, nodeData)
    return superFunc(self, nodeData) * EconomySettings.repair.paintWearSpeed
end

function RepairEconomicsSpec:showInfo(superFunc, box)
    superFunc(self, box)
    local history = self.repairHistory
    local price = self:getPrice()
    local sellPrice = self:getSellPrice()
    if sellPrice > 0 and price > 0 then
        box:addLine(Formatter.text("ro_restwert"), string.format("%s (%s)", Formatter.money(sellPrice), Formatter.percent(sellPrice / price, 0)))
    end
    local factor = RepairEconomics.getFactor(self)
    if factor > 1.01 then
        box:addLine(Formatter.text("ro_faktor"), "x " .. Formatter.number(factor, 2))
    end
    local repairPrice = self:getRepairPrice()
    if repairPrice >= 1 then
        box:addLine(Formatter.text("ro_reparatur"), Formatter.money(repairPrice))
    end
    if history.totalCosts > 0 then
        box:addLine(Formatter.text("ro_bisher"), string.format("%s (%dx)", Formatter.money(history.totalCosts), history.numRepairs))
    end
    if EconomySettings.repair.displayHoursFactor ~= 1 then
        local hours = RepairEconomics.getHours(self) * EconomySettings.repair.displayHoursFactor
        box:addLine(Formatter.text("ro_stunden"), Formatter.number(hours, 0) .. " h")
    end
    local _, level = RepairEconomics.getRating(self)
    if HINTS[level] ~= nil then
        box:addLine(Formatter.text("ro_hinweis"), Formatter.text(HINTS[level]))
    end
end

--- Warns the driver once per level.
function RepairEconomicsSpec:onUpdateTick(dt, isActiveForInput, isActiveForInputIgnoreSelection, isSelected)
    if not self.isClient or not isActiveForInputIgnoreSelection then
        return
    end
    local history = self.repairHistory
    history.timer = history.timer - dt
    if history.timer > 0 then
        return
    end
    history.timer = CHECK_INTERVAL_MS
    local _, level = RepairEconomics.getRating(self)
    if level > history.warnedLevel then
        history.warnedLevel = level
        g_currentMission:addIngameNotification(FSBaseMission.INGAME_NOTIFICATION_CRITICAL,
            Formatter.format(MESSAGES[level], self:getFullName()))
    end
end
