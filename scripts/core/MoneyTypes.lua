-- Names of the money types as they appear in the finance statistics of the game.

MoneyTypes = {}

--- Sources of the bookings this mod makes itself.
MoneyTypes.SOURCE_FLEET_TAX = "fleetTax"
MoneyTypes.SOURCE_PROPERTY_TAX = "propertyTax"
MoneyTypes.SOURCE_INTEREST = "interestCredit"
MoneyTypes.SOURCE_HELPER = "helperWage"

MoneyTypes.STATISTIC_WAGES = "wagePayment"
MoneyTypes.STATISTIC_FUEL = "purchaseFuel"

local modName = g_currentModName
local interestType = nil

--- Returns the statistic of a money type, for example "purchaseFuel".
function MoneyTypes.getStatistic(moneyType)
    if type(moneyType) == "table" and moneyType.statistic ~= nil then
        return moneyType.statistic
    end
    return nil
end

--- Returns the title shown in the finance menu.
function MoneyTypes.getTitle(moneyType)
    if type(moneyType) == "table" and moneyType.title ~= nil then
        return Formatter.text(moneyType.title)
    end
    return nil
end

--- Registers the interest as a line of its own. Server and clients need the same order.
function MoneyTypes.register()
    if interestType == nil then
        interestType = MoneyType.register("other", "ao_finance_zins", modName)
    end
end

function MoneyTypes.getInterest()
    return interestType or MoneyType.OTHER
end

function MoneyTypes.getPropertyTax()
    return MoneyType.PROPERTY_MAINTENANCE
end

function MoneyTypes.getFleetTax()
    return MoneyType.VEHICLE_RUNNING_COSTS
end

--- Seeds, fertilizer, fuel and everything else a machine uses up.
function MoneyTypes.isOperatingSupply(moneyType)
    return moneyType == MoneyType.PURCHASE_FUEL
        or moneyType == MoneyType.PURCHASE_SEEDS
        or moneyType == MoneyType.PURCHASE_FERTILIZER
        or moneyType == MoneyType.PURCHASE_CONSUMABLES
        or moneyType == MoneyType.PURCHASE_PALLETS
        or moneyType == MoneyType.PURCHASE_WATER
end
