-- Decides on every payment for a helper. Runs on the server.

HelperBilling = {}

--- Running jobs by job object: { farmId, isFixed, price }.
local jobs = {}

local function notify(farmId, key, values)
    if EconomySettings.helper.notification then
        Notifier.send(farmId, key, values)
    end
end

--- The helper buys these only while working. Refills by hand pass no vehicle or another type.
local function isHelperSupply(moneyType)
    return moneyType == MoneyType.PURCHASE_FUEL or moneyType == MoneyType.PURCHASE_SEEDS or moneyType == MoneyType.PURCHASE_FERTILIZER
end

--- Returns the amount the farm has to pay, or nil when it pays nothing.
function HelperBilling.adjust(amount, farmId, moneyType)
    local settings = EconomySettings.helper
    if amount >= 0 or not settings.isActive or not FarmAccess.isPlayerFarm(farmId) then
        return amount
    end

    local job = BookingContext.job
    if job ~= nil and moneyType == MoneyType.AI then
        if jobs[job] ~= nil and jobs[job].isFixed then
            return nil
        end
        return amount * HelperMarket.getWageFactor()
    end
    if settings.freeSupplies and isHelperSupply(moneyType) and BookingContext.getActiveJob(BookingContext.vehicle) ~= nil then
        return nil
    end
    return amount
end

local function hire(job, farmId, task)
    local price = HelperMarket.getPrice("fixedWage")
    local isFixed = HelperMarket.isFixedPrice()
    jobs[job] = { farmId = farmId, isFixed = isFixed, price = price }
    if isFixed then
        notify(farmId, "hl_eingestelltFest", { { Notifier.KEY, task.text }, { Notifier.MONEY, price } })
    else
        notify(farmId, "hl_eingestelltStunde", { { Notifier.KEY, HelperMarket.getWageLevelKey() }, { Notifier.FACTOR, HelperMarket.getWageFactor() } })
    end
end

local function refuse(farmId, task, demand)
    if HelperMarket.isFixedPrice() then
        notify(farmId, "hl_keineHelferFest", { { Notifier.KEY, task.text }, { Notifier.MONEY, HelperMarket.getPrice("fixedWage") },
            { Notifier.MONEY, demand } })
    else
        notify(farmId, "hl_keineHelfer")
    end
end

--- Starts a job only if a helper is free for it.
local function startJob(aiSystem, superFunc, job, farmId)
    local vehicle = BookingContext.getJobVehicle(job)
    if FarmEconomy.isRunning and EconomySettings.helper.isActive and vehicle ~= nil and FarmAccess.isPlayerFarm(farmId) then
        local isFree, task, demand = HelperMarket.findHelper(vehicle)
        if not isFree then
            refuse(farmId, task, demand)
            return
        end
        hire(job, farmId, task)
    end
    return superFunc(aiSystem, job, farmId)
end

--- A job stopped by the player counts as aborted.
local function isFinished(aiMessage)
    return aiMessage ~= nil and aiMessage:getType() == AIMessageType.OK and not aiMessage:isa(AIMessageSuccessStoppedByUser)
end

--- Pays the fixed price once the job has ended.
function HelperBilling:onJobStopped(job, aiMessage)
    local entry = jobs[job]
    jobs[job] = nil
    if entry ~= nil and entry.isFixed then
        if EconomySettings.helper.onlyOnSuccess and not isFinished(aiMessage) then
            notify(entry.farmId, "hl_abgebrochen")
        elseif entry.price > 0 then
            BookingContext.runForJob(job, MoneyPipeline.book, entry.farmId, -entry.price, MoneyType.AI, MoneyTypes.SOURCE_HELPER)
            notify(entry.farmId, "hl_bezahlt", { { Notifier.MONEY, entry.price } })
        end
    end
    CashBook.finishJob(job)
end

function HelperBilling.start()
    if FarmAccess.isServer() then
        g_messageCenter:subscribe(MessageType.AI_JOB_STOPPED, HelperBilling.onJobStopped, HelperBilling)
    end
end

function HelperBilling.stop()
    g_messageCenter:unsubscribeAll(HelperBilling)
    jobs = {}
end

AISystem.startJob = Utils.overwrittenFunction(AISystem.startJob, startJob)
