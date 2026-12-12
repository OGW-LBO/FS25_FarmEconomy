-- Vehicle specialization. Saves the account of a machine, counts area and fuel and opens the
-- farm computer from the seat.

MachineAccountSpec = {}

MachineAccountSpec.NAME = g_currentModName .. ".aoMaschinen"

local FUEL_TYPES = { "DIESEL", "DEF", "ELECTRICCHARGE", "METHANE" }

function MachineAccountSpec.prerequisitesPresent(specializations)
    return true
end

function MachineAccountSpec.initSpecialization()
    local schema = Vehicle.xmlSchemaSavegame
    local key = "vehicles.vehicle(?)." .. MachineAccountSpec.NAME .. ".konto(?)"
    schema:register(XMLValueType.INT, key .. "#jahr", "Year, 0 for the whole life", 0)
    schema:register(XMLValueType.BOOL, key .. "#altbestand", "The machine was already used at the start", false)
    schema:register(XMLValueType.FLOAT, key .. "#msStart", "Operating time at the start", 0)
    schema:register(XMLValueType.FLOAT, key .. "#msEnde", "Operating time at the end, -1 while running", -1)
    schema:register(XMLValueType.FLOAT, key .. "#wertStart", "Value at the start", 0)
    schema:register(XMLValueType.FLOAT, key .. "#wertEnde", "Value at the end, -1 while running", -1)
    for _, field in ipairs(MachineAccounts.FIELDS) do
        schema:register(XMLValueType.FLOAT, key .. "#" .. field.attribute, "Sum of " .. field.key, 0)
    end
    schema:register(XMLValueType.STRING, key .. ".kraftstoff(?)#typ", "Fuel type")
    schema:register(XMLValueType.FLOAT, key .. ".kraftstoff(?)#liter", "Liters", 0)
    schema:register(XMLValueType.FLOAT, key .. ".kraftstoff(?)#kosten", "Costs", 0)
end

function MachineAccountSpec.registerEventListeners(vehicleType)
    SpecializationUtil.registerEventListener(vehicleType, "onLoad", MachineAccountSpec)
    SpecializationUtil.registerEventListener(vehicleType, "onUpdateTick", MachineAccountSpec)
    SpecializationUtil.registerEventListener(vehicleType, "onFillUnitFillLevelChanged", MachineAccountSpec)
    SpecializationUtil.registerEventListener(vehicleType, "onRegisterActionEvents", MachineAccountSpec)
end

local function readAccount(xmlFile, key)
    local account = MachineAccounts.createAccount(xmlFile:getValue(key .. "#jahr", 0), xmlFile:getValue(key .. "#msStart", 0),
        xmlFile:getValue(key .. "#wertStart", 0))
    account.isUsed = xmlFile:getValue(key .. "#altbestand", false)
    account.endMs = xmlFile:getValue(key .. "#msEnde", -1)
    account.endValue = xmlFile:getValue(key .. "#wertEnde", -1)
    for _, field in ipairs(MachineAccounts.FIELDS) do
        account[field.key] = xmlFile:getValue(key .. "#" .. field.attribute, 0)
    end
    xmlFile:iterate(key .. ".kraftstoff", function(_, fuelKey)
        account.fuel[xmlFile:getValue(fuelKey .. "#typ", "?")] = {
            liters = xmlFile:getValue(fuelKey .. "#liter", 0),
            costs = xmlFile:getValue(fuelKey .. "#kosten", 0),
        }
    end)
    return account
end

function MachineAccountSpec:onLoad(savegame)
    self.machineAccount = { total = nil, years = {}, actionEvents = {} }
    if savegame == nil then
        return
    end
    savegame.xmlFile:iterate(savegame.key .. "." .. MachineAccountSpec.NAME .. ".konto", function(_, key)
        local account = readAccount(savegame.xmlFile, key)
        if account.year == 0 then
            self.machineAccount.total = account
        else
            self.machineAccount.years[account.year] = account
        end
    end)
end

local function writeAccount(xmlFile, key, account)
    xmlFile:setValue(key .. "#jahr", account.year)
    xmlFile:setValue(key .. "#altbestand", account.isUsed)
    xmlFile:setValue(key .. "#msStart", account.startMs)
    xmlFile:setValue(key .. "#msEnde", account.endMs)
    xmlFile:setValue(key .. "#wertStart", account.startValue)
    xmlFile:setValue(key .. "#wertEnde", account.endValue)
    for _, field in ipairs(MachineAccounts.FIELDS) do
        xmlFile:setValue(key .. "#" .. field.attribute, account[field.key])
    end
    local i = 0
    for name, fuel in pairs(account.fuel) do
        local fuelKey = string.format("%s.kraftstoff(%d)", key, i)
        xmlFile:setValue(fuelKey .. "#typ", name)
        xmlFile:setValue(fuelKey .. "#liter", fuel.liters)
        xmlFile:setValue(fuelKey .. "#kosten", fuel.costs)
        i = i + 1
    end
end

function MachineAccountSpec:saveToXMLFile(xmlFile, key, usedModNames)
    local accounts = self.machineAccount
    if accounts == nil or accounts.total == nil then
        return
    end
    writeAccount(xmlFile, key .. ".konto(0)", accounts.total)
    local i = 1
    for _, account in pairs(accounts.years) do
        writeAccount(xmlFile, string.format("%s.konto(%d)", key, i), account)
        i = i + 1
    end
end

local function isFuelTank(vehicle, fillUnitIndex, fillType)
    local spec = vehicle.spec_motorized
    for _, consumer in pairs(spec ~= nil and spec.consumers or {}) do
        if consumer.fillUnitIndex == fillUnitIndex and consumer.fillType == fillType then
            for _, name in ipairs(FUEL_TYPES) do
                if fillType == FillType[name] then
                    return true
                end
            end
        end
    end
    return false
end

--- Counts what the engine takes out of the tank, not what a hose pumps out of it.
function MachineAccountSpec:onFillUnitFillLevelChanged(fillUnitIndex, fillLevelDelta, fillType, toolType, fillPositionData, appliedDelta)
    if self.isServer and appliedDelta ~= nil and appliedDelta < 0 and isFuelTank(self, fillUnitIndex, fillType) then
        local price = g_currentMission.economyManager:getCostPerLiter(fillType) or 0
        MachineAccounts.bookFuel(self, fillType, -appliedDelta, -appliedDelta * price)
    end
end

--- Returns the area worked since the last call. Work areas of one type lie side by side, the
--- ones of different types work on the same ground.
local function getWorkedHectares(workAreas)
    local byType, largest = {}, 0
    for _, workArea in ipairs(workAreas) do
        local time = workArea.lastProcessingTime or 0
        if time > (workArea.machineAccountTime or 0) then
            workArea.machineAccountTime = time
            local areaType = workArea.type or 0
            byType[areaType] = (byType[areaType] or 0) + (workArea.lastWorkedHectares or 0)
            largest = math.max(largest, byType[areaType])
        end
    end
    return largest
end

function MachineAccountSpec:onUpdateTick(dt, isActiveForInput, isActiveForInputIgnoreSelection, isSelected)
    local spec = self.spec_workArea
    if not self.isServer or spec == nil or #spec.workAreas == 0 then
        return
    end
    local hectares = getWorkedHectares(spec.workAreas)
    if hectares > 0 then
        MachineAccounts.bookCost(self, "ha", hectares)
        if self.rootVehicle ~= self then
            MachineAccounts.bookCost(self.rootVehicle, "towedHa", hectares)
        end
    end
end

function MachineAccountSpec:onRegisterActionEvents(isActiveForInput, isActiveForInputIgnoreSelection)
    if not self.isClient then
        return
    end
    local actionEvents = self.machineAccount.actionEvents
    self:clearActionEventsTable(actionEvents)
    if self.getIsEntered ~= nil and self:getIsEntered() and isActiveForInputIgnoreSelection then
        local _, eventId = self:addActionEvent(actionEvents, InputAction.AO_BUCH, self, FarmTablet.open, false, true, false, true, nil)
        g_inputBinding:setActionEventTextPriority(eventId, GS_PRIO_VERY_LOW)
    end
end
