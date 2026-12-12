-- Lowers the income from crops and products. Milk, animals, wood, bales and contracts stay.

SellingPrices = {}

local SETTING_BY_STATISTIC = {
    harvestIncome = "priceCrops",
    soldProducts = "priceProducts",
}

--- Returns whether the factors apply to this money type.
function SellingPrices.isAffected(moneyType)
    return SETTING_BY_STATISTIC[MoneyTypes.getStatistic(moneyType) or ""] ~= nil
end

function SellingPrices.getFactor(moneyType)
    local key = SETTING_BY_STATISTIC[MoneyTypes.getStatistic(moneyType) or ""]
    if key == nil or not EconomySettings.economy.pricesEnabled then
        return 1
    end
    return EconomySettings.economy[key]
end
