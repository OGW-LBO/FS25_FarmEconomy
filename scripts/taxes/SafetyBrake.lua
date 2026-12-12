-- Keeps the taxes from ruining a farm. Per day the mod takes only a share of the usual
-- income, and below a minimum balance it takes nothing.

SafetyBrake = {}

SafetyBrake.REASON_BUDGET = "budget"
SafetyBrake.REASON_BALANCE = "balance"

--- A balance of so many times the tax due lifts the daily budget, by the value of the setting.
SafetyBrake.CUSHION_MULTIPLES = { [0] = 0, 10, 20, 50 }

local farms = {}
local charges = {}

local function getData(farmId)
    local data = farms[farmId]
    if data == nil then
        data = { incomeToday = 0, chargedToday = 0, days = {}, lastCapping = nil }
        farms[farmId] = data
    end
    return data
end

function SafetyBrake.addIncome(farmId, amount)
    local data = getData(farmId)
    data.incomeToday = data.incomeToday + amount
end

--- Returns the average income per day. Days without income count as well.
function SafetyBrake.getDailyIncome(farmId)
    local data = getData(farmId)
    if #data.days == 0 then
        return data.incomeToday
    end
    local sum = 0
    for _, income in ipairs(data.days) do
        sum = sum + income
    end
    return sum / #data.days
end

function SafetyBrake.getChargedToday(farmId)
    return getData(farmId).chargedToday
end

function SafetyBrake.getDailyBudget(farmId)
    return SafetyBrake.getDailyIncome(farmId) * EconomySettings.economy.brakeShare
end

--- Returns the last cut as { day, requested, charged, reason }, or nil.
function SafetyBrake.getLastCapping(farmId)
    return getData(farmId).lastCapping
end

function SafetyBrake.getCushionMultiple()
    return SafetyBrake.CUSHION_MULTIPLES[EconomySettings.economy.brakeCushion] or 0
end

--- Returns how much of the requested amount may be charged now, and why it was cut.
function SafetyBrake.getAllowance(farmId, requested)
    local settings = EconomySettings.economy
    if not settings.brakeEnabled then
        return requested, nil
    end

    local balance = FarmAccess.getBalance(farmId)
    local multiple = SafetyBrake.getCushionMultiple()
    local hasCushion = multiple > 0 and balance >= requested * multiple
    local allowed, reason = requested, nil
    if not hasCushion and SafetyBrake.getDailyIncome(farmId) > 0 then
        local rest = math.max(0, SafetyBrake.getDailyBudget(farmId) - getData(farmId).chargedToday)
        if rest < allowed then
            allowed, reason = rest, SafetyBrake.REASON_BUDGET
        end
    end

    local available = math.max(0, balance - settings.minBalance)
    if available < allowed then
        allowed, reason = available, SafetyBrake.REASON_BALANCE
    end
    return allowed, reason
end

--- Adds a tax to the charges of this month. onBooked receives the amount really taken.
function SafetyBrake.addCharge(farmId, amount, moneyType, source, onBooked)
    if amount > 0 then
        table.insert(charges, { farmId = farmId, amount = amount, moneyType = moneyType, source = source, onBooked = onBooked })
    end
end

local function notifyCapping(farmId, capping)
    local waived = capping.requested - capping.charged
    if waived >= 1 and EconomySettings.economy.notifications then
        local key = capping.reason == SafetyBrake.REASON_BALANCE and "ao_msg_bremseKonto" or "ao_msg_bremseDeckel"
        Notifier.send(farmId, key, { { Notifier.MONEY, waived } })
    end
end

local function chargeFarm(farmId, farmCharges, requested)
    local allowed, reason = SafetyBrake.getAllowance(farmId, requested)
    local ratio = math.min(1, allowed / requested)
    local data = getData(farmId)
    for _, charge in ipairs(farmCharges) do
        local amount = charge.amount * ratio
        if amount > 0 then
            MoneyPipeline.book(farmId, -amount, charge.moneyType, charge.source)
            data.chargedToday = data.chargedToday + amount
            charge.onBooked(amount)
        end
    end
    if ratio < 1 then
        data.lastCapping = { day = GameClock.getDay(), requested = requested, charged = requested * ratio, reason = reason }
        notifyCapping(farmId, data.lastCapping)
        Logging.info("[FarmEconomy] Safety brake (%s), farm %d: %.0f of %.0f charged.", reason, farmId, requested * ratio, requested)
    end
end

--- Books all collected taxes. Those of one farm share the budget, so none of them goes short.
function SafetyBrake.settle()
    local byFarm = {}
    for _, charge in ipairs(charges) do
        local entry = byFarm[charge.farmId] or { requested = 0, charges = {} }
        byFarm[charge.farmId] = entry
        entry.requested = entry.requested + charge.amount
        table.insert(entry.charges, charge)
    end
    charges = {}
    for farmId, entry in pairs(byFarm) do
        chargeFarm(farmId, entry.charges, entry.requested)
    end
end

function SafetyBrake.onDayChanged()
    local numDays = EconomySettings.economy.brakeWindow
    for farmId, data in pairs(farms) do
        if FarmAccess.getFarm(farmId) == nil then
            farms[farmId] = nil
        else
            table.insert(data.days, data.incomeToday)
            while #data.days > numDays do
                table.remove(data.days, 1)
            end
            data.incomeToday, data.chargedToday = 0, 0
        end
    end
end

function SafetyBrake.onFarmDeleted(farmId)
    farms[farmId] = nil
end

function SafetyBrake.save(xmlFile, root)
    local i = 0
    for farmId, data in pairs(farms) do
        local key = string.format("%s.bremse.farm(%d)", root, i)
        xmlFile:setInt(key .. "#id", farmId)
        xmlFile:setFloat(key .. "#heute", data.incomeToday)
        xmlFile:setFloat(key .. "#abgebucht", data.chargedToday)
        for j, income in ipairs(data.days) do
            xmlFile:setFloat(string.format("%s.tag(%d)#einnahmen", key, j - 1), income)
        end
        i = i + 1
    end
end

function SafetyBrake.load(xmlFile, root)
    xmlFile:iterate(root .. ".bremse.farm", function(_, key)
        local data = getData(xmlFile:getInt(key .. "#id", 0))
        data.incomeToday = xmlFile:getFloat(key .. "#heute", 0)
        data.chargedToday = xmlFile:getFloat(key .. "#abgebucht", 0)
        xmlFile:iterate(key .. ".tag", function(_, dayKey)
            table.insert(data.days, xmlFile:getFloat(dayKey .. "#einnahmen", 0))
        end)
    end)
end

function SafetyBrake.reset()
    farms, charges = {}, {}
end

function SafetyBrake.getStatusLines()
    local settings = EconomySettings.economy
    local lines = { string.format("  Safety brake: %s, share %.2f, %d days, cushion x%d, minimum balance %s",
        tostring(settings.brakeEnabled), settings.brakeShare, settings.brakeWindow,
        SafetyBrake.getCushionMultiple(), Formatter.money(settings.minBalance)) }
    for farmId in pairs(farms) do
        table.insert(lines, string.format("    farm %d: income per day %s, charged today %s", farmId,
            Formatter.money(SafetyBrake.getDailyIncome(farmId)), Formatter.money(SafetyBrake.getChargedToday(farmId))))
    end
    return lines
end
