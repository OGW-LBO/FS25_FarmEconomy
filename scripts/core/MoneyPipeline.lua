-- The only place where the mod changes money. Every booking of the game passes through here
-- once: helper costs first, then the selling prices, then the books.

MoneyPipeline = {}

--- Source of the booking in progress, set for the bookings of this mod.
MoneyPipeline.source = nil

--- Books money of the mod itself. The helper rules and the price factors leave it alone.
function MoneyPipeline.book(farmId, amount, moneyType, source)
    MoneyPipeline.source = source
    g_currentMission:addMoney(amount, farmId, moneyType, true, true)
    MoneyPipeline.source = nil
end

--- Writes a booking into the books. Called after the money has arrived, so the balance fits.
local function record(farmId, amount, moneyType)
    local exception = MoneyTypeFilter.getException(moneyType)
    if amount == 0 or exception == MoneyTypeFilter.SKIP_ALL or not FarmAccess.isPlayerFarm(farmId) then
        return
    end
    AnnualReport.book(farmId, moneyType, amount)
    if exception ~= MoneyTypeFilter.SKIP_CASH_BOOK then
        CashBook.book(farmId, moneyType, amount, MoneyPipeline.source)
    end
    MachineAccounts.book(farmId, moneyType, amount)
end

--- Returns the amount to book, or nil when the booking is dropped.
function MoneyPipeline.process(amount, farmId, moneyType)
    if MoneyPipeline.source == nil then
        amount = HelperBilling.adjust(amount, farmId, moneyType)
        if amount == nil then
            return nil
        end
    end

    MoneyTypeFilter.remember(moneyType, amount)
    if amount > 0 and MoneyPipeline.source == nil and FarmAccess.isPlayerFarm(farmId)
            and MoneyTypeFilter.getException(moneyType) ~= MoneyTypeFilter.SKIP_ALL then
        PriceAutomation.addRevenue(moneyType, amount)
        amount = amount * SellingPrices.getFactor(moneyType)
        SafetyBrake.addIncome(farmId, amount)
    end
    return amount
end

local function addMoney(mission, superFunc, amount, farmId, moneyType, ...)
    if not FarmEconomy.isRunning or amount == nil or amount == 0 or not FarmAccess.isServer() then
        return superFunc(mission, amount, farmId, moneyType, ...)
    end
    amount = MoneyPipeline.process(amount, farmId, moneyType)
    if amount ~= nil then
        superFunc(mission, amount, farmId, moneyType, ...)
        record(farmId, amount, moneyType)
    end
end

FSBaseMission.addMoney = Utils.overwrittenFunction(FSBaseMission.addMoney, addMoney)
