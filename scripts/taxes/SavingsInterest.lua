-- Interest on the balance minus the loan, paid every month in two tiers.

SavingsInterest = {}

local SECOND_TIER_SHARE = 0.5

local lastPayments = {}

--- Returns the interest of one month and the amount it is paid on.
function SavingsInterest.calculate(balance, loan)
    local settings = EconomySettings.economy
    local base = balance - loan
    if base <= 0 then
        return 0, base
    end
    local limit1 = settings.interestLimit1
    local limit2 = math.max(limit1, settings.interestLimit2)
    local firstTier = math.min(base, limit1)
    local secondTier = math.max(0, math.min(base, limit2) - limit1)
    local perYear = (firstTier + secondTier * SECOND_TIER_SHARE) * settings.interestRate
    return perYear / GameClock.MONTHS_PER_YEAR, base
end

--- Returns the last payment of a farm as { base, interest }, or nil.
function SavingsInterest.getLastPayment(farmId)
    return lastPayments[farmId]
end

function SavingsInterest.onPeriodChanged()
    if not EconomySettings.economy.interestEnabled then
        return
    end
    for _, farmId in ipairs(FarmAccess.getPlayerFarmIds()) do
        local interest, base = SavingsInterest.calculate(FarmAccess.getBalance(farmId), FarmAccess.getLoan(farmId))
        interest = Formatter.round(interest)
        if interest > 0 then
            MoneyPipeline.book(farmId, interest, MoneyTypes.getInterest(), MoneyTypes.SOURCE_INTEREST)
            lastPayments[farmId] = { base = base, interest = interest }
            Logging.info("[FarmEconomy] Interest, farm %d: %d on %.0f.", farmId, interest, base)
        end
    end
end

function SavingsInterest.reset()
    lastPayments = {}
end
