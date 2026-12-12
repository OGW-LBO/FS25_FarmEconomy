-- Turns the accounts into the figures a player can compare: costs per hour and per hectare,
-- consumption and whether leasing would have been cheaper.

MachineReport = {}

--- Periods in the order of the buttons, the ids are part of the export files.
MachineReport.YEAR = 1
MachineReport.LAST_YEAR = 2
MachineReport.TOTAL = 3
MachineReport.PERIOD_IDS = { "jahr", "vorjahr", "gesamt" }

--- Numbers of an entry in the order of the network stream.
MachineReport.FIELDS = { "hours", "recordedHours", "days", "depreciation", "repair", "fuelCosts", "liters", "leasing", "fleetTax",
    "wages", "supplies", "ha", "towedHa", "value", "condition", "leasingPerDay", "leasingPerHour" }

--- Leasing counts as better when it would have saved a fifth.
local LEASING_ADVANTAGE = 0.8

--- Entries received for the display by farm.
MachineReport.packets = {}

local function getAccount(vehicle, period)
    local yearAccount = MachineAccounts.getYearAccount(vehicle)
    if period == MachineReport.TOTAL then
        return vehicle.machineAccount.total
    elseif period == MachineReport.LAST_YEAR then
        return vehicle.machineAccount.years[GameClock.getYear() - 1]
    end
    return yearAccount
end

local function addFuel(entry, account)
    for name, fuel in pairs(account.fuel) do
        entry.fuelCosts = entry.fuelCosts + fuel.costs
        entry.liters = entry.liters + fuel.liters
        table.insert(entry.fuel, { name = name, liters = fuel.liters, costs = fuel.costs })
    end
    table.sort(entry.fuel, function(a, b) return a.name < b.name end)
end

--- Machines that were used before the recording show their whole life, as far as it is known.
local function addFormerLife(entry, vehicle)
    entry.isUsed = true
    entry.hours = vehicle.operatingTime / MachineAccounts.MS_PER_HOUR
    entry.days = math.max(entry.days, Formatter.round(vehicle.age * GameClock.getDaysPerPeriod()))
    if not entry.isLeased then
        entry.depreciation = math.max(entry.depreciation, vehicle:getPrice() - entry.value)
    end
end

--- Returns the raw numbers of a machine, or nil without an account for the period.
function MachineReport.createEntry(vehicle, period)
    local account = getAccount(vehicle, period)
    if account == nil then
        return nil
    end
    local endMs = account.endMs >= 0 and account.endMs or vehicle.operatingTime
    local value = MachineAccounts.getValue(vehicle)
    local endValue = account.endValue >= 0 and account.endValue or value
    local entry = {
        vehicle = vehicle,
        name = vehicle:getFullName(),
        isLeased = FleetTax.isLeased(vehicle),
        hasMotor = vehicle.spec_motorized ~= nil,
        isUsed = false,
        days = account.days,
        depreciation = math.max(0, account.startValue - endValue),
        repair = account.repair,
        fuelCosts = 0,
        liters = 0,
        leasing = account.leasing,
        fleetTax = account.fleetTax,
        wages = account.wages,
        supplies = account.supplies,
        ha = account.ha,
        towedHa = account.towedHa,
        value = value,
        condition = 1 - vehicle:getDamageAmount(),
        fuel = {},
    }
    entry.hours = math.max(0, endMs - account.startMs) / MachineAccounts.MS_PER_HOUR
    entry.recordedHours = entry.hours
    entry.leasingPerDay, entry.leasingPerHour = MachineAccounts.getLeasingRates(vehicle)
    addFuel(entry, account)
    if period == MachineReport.TOTAL and account.isUsed then
        addFormerLife(entry, vehicle)
    end
    return entry
end

local function compareWithLeasing(entry, months)
    entry.ownership = entry.depreciation + entry.repair + entry.fleetTax
    if entry.isLeased or entry.isUsed then
        return
    end
    local fixed = entry.leasingPerDay * entry.days
    entry.leasingCosts = fixed + entry.leasingPerHour * entry.hours
    entry.isLeasingBetter = months >= 1 and entry.leasingCosts < entry.ownership * LEASING_ADVANTAGE
    if entry.leasingPerHour > 0 and entry.ownership > fixed then
        entry.breakEvenHours = (entry.ownership - fixed) / entry.leasingPerHour
    end
end

--- Adds the figures. Wages and supplies belong to the work, not to the machine, so they are
--- listed but not part of its costs.
function MachineReport.addFigures(entry)
    entry.sum = entry.depreciation + entry.repair + entry.fuelCosts + entry.leasing + entry.fleetTax
    entry.area = entry.ha > 0 and entry.ha or entry.towedHa
    if entry.hours > 0.05 then
        entry.costsPerHour = entry.sum / entry.hours
    end
    if entry.recordedHours > 0.05 and entry.liters > 0 then
        entry.litersPerHour = entry.liters / entry.recordedHours
    end
    if entry.area > 0.01 then
        entry.costsPerHa = not entry.isUsed and entry.sum / entry.area or nil
        entry.litersPerHa = entry.liters > 0 and entry.liters / entry.area or nil
    end
    local months = entry.days / GameClock.getDaysPerPeriod()
    if months >= 0.5 then
        entry.hoursPerMonth = entry.hours / months
    end
    compareWithLeasing(entry, months)
    return entry
end

--- Returns the complete figures of a machine, or nil without an account for the period.
function MachineReport.evaluate(vehicle, period)
    local entry = MachineReport.createEntry(vehicle, period)
    return entry ~= nil and MachineReport.addFigures(entry) or nil
end

--- Returns the machines of a farm that have an account.
function MachineReport.getVehicles(farmId)
    local vehicles = {}
    for _, vehicle in ipairs(g_currentMission.vehicleSystem.vehicles) do
        if vehicle:getOwnerFarmId() == farmId and MachineAccounts.isRecorded(vehicle) then
            table.insert(vehicles, vehicle)
        end
    end
    return vehicles
end

function MachineReport.createPacket(farmId, period)
    local packet = { farmId = farmId, period = period, isRecording = MachineAccounts.isRecording(), entries = {} }
    if packet.isRecording then
        for _, vehicle in ipairs(MachineReport.getVehicles(farmId)) do
            table.insert(packet.entries, MachineReport.createEntry(vehicle, period))
        end
    end
    return packet
end

function MachineReport.request(farmId, period)
    FarmDataRequest.send(FarmDataRequest.MACHINES, farmId, period)
end

function MachineReport.receive(packet)
    for _, entry in ipairs(packet.entries) do
        MachineReport.addFigures(entry)
    end
    MachineReport.packets[packet.farmId] = packet
    FarmTablet.onDataReceived(packet.farmId)
end

local function getPeriod(id)
    for period, name in ipairs(MachineReport.PERIOD_IDS) do
        if name == id then
            return period
        end
    end
    return MachineReport.YEAR
end

local function formatOptional(value, text)
    return value ~= nil and string.format(text, value) or "-"
end

local function describe(vehicle, period)
    local entry = MachineReport.evaluate(vehicle, period)
    if entry == nil then
        return vehicle:getFullName() .. ": no figures for this period"
    end
    return table.concat({
        string.format("%s (%s, %s)", entry.name, MachineReport.PERIOD_IDS[period], entry.isLeased and "leased" or "owned"),
        string.format("  %.1f h on %d days, %.2f ha, %.2f ha with implements", entry.hours, entry.days, entry.ha, entry.towedHa),
        string.format("  depreciation %.0f, repair %.0f, fuel %.0f, fleet tax %.0f, leasing %.0f, sum %.0f",
            entry.depreciation, entry.repair, entry.fuelCosts, entry.fleetTax, entry.leasing, entry.sum),
        string.format("  helper wages %.0f, supplies %.0f", entry.wages, entry.supplies),
        string.format("  per hour %s, per ha %s, %s l/h, %s l/ha", formatOptional(entry.costsPerHour, "%.1f"),
            formatOptional(entry.costsPerHa, "%.1f"), formatOptional(entry.litersPerHour, "%.1f"), formatOptional(entry.litersPerHa, "%.1f")),
    }, "\n")
end

local function getObstacle()
    if not FarmAccess.isServer() then
        return "Only the server counts the costs, please use the farm computer."
    elseif not MachineAccounts.isRecording() then
        return "The machine accounts are switched off."
    end
    return nil
end

local function describeCurrent(periodId)
    local vehicle = g_localPlayer ~= nil and g_localPlayer:getCurrentVehicle() or nil
    local obstacle = getObstacle() or vehicle == nil and "Enter a vehicle first." or nil
    if obstacle ~= nil then
        return obstacle
    end
    local lines = {}
    for _, machine in ipairs(vehicle:getChildVehicles()) do
        if MachineAccounts.isRecorded(machine) then
            table.insert(lines, describe(machine, getPeriod(periodId)))
        end
    end
    return table.concat(lines, "\n")
end

local function listAll(periodId)
    local obstacle = getObstacle()
    if obstacle ~= nil then
        return obstacle
    end
    local lines = {}
    for _, farmId in ipairs(FarmAccess.getPlayerFarmIds()) do
        for _, vehicle in ipairs(MachineReport.getVehicles(farmId)) do
            local entry = MachineReport.evaluate(vehicle, getPeriod(periodId))
            if entry ~= nil then
                table.insert(lines, string.format("farm %d | %s | %.1f h | %.0f | %s per hour", farmId, entry.name, entry.hours,
                    entry.sum, formatOptional(entry.costsPerHour, "%.1f")))
            end
        end
    end
    return table.concat(lines, "\n")
end

function MachineReport.start()
    FarmDataRequest.register(FarmDataRequest.MACHINES, MachineReport.createPacket, MachineReportEvent, MachineReport.receive)
    ConsoleCommands.add("aoMaschinen", "Shows the costs of the current vehicle", describeCurrent, "[jahr|vorjahr|gesamt]")
    ConsoleCommands.add("aoMaschinenListe", "Lists the costs of all machines", listAll, "[jahr|vorjahr|gesamt]")
end

function MachineReport.reset()
    MachineReport.packets = {}
end
