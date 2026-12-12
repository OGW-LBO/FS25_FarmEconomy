-- Monthly tax on the land a farm has bought.

PropertyTax = {}

--- Returns the value, the number and the hectares of the farmlands of a farm.
function PropertyTax.getLand(farmId)
    local value, count, hectares = 0, 0, 0
    local pricePerHa = g_farmlandManager:getPricePerHa() or 0
    for _, farmland in pairs(g_farmlandManager:getFarmlands()) do
        if g_farmlandManager:getFarmlandOwner(farmland.id) == farmId then
            local area = farmland.areaInHa or 0
            local price = farmland.price or 0
            value = value + (price > 0 and price or area * pricePerHa)
            hectares = hectares + area
            count = count + 1
        end
    end
    return value, count, hectares
end

--- Returns the tax of one month.
function PropertyTax.getMonthlyTax(landValue)
    local settings = EconomySettings.economy
    return settings.propertyTaxEnabled and landValue * settings.propertyTaxPerYear / GameClock.MONTHS_PER_YEAR or 0
end

--- Hands the tax of a new month to the safety brake.
function PropertyTax.onPeriodChanged()
    if not EconomySettings.economy.propertyTaxEnabled then
        return
    end
    for _, farmId in ipairs(FarmAccess.getPlayerFarmIds()) do
        local value, count, hectares = PropertyTax.getLand(farmId)
        SafetyBrake.addCharge(farmId, PropertyTax.getMonthlyTax(value), MoneyTypes.getPropertyTax(), MoneyTypes.SOURCE_PROPERTY_TAX,
            function(amount)
                Logging.info("[FarmEconomy] Property tax, farm %d: %d farmlands, %.1f ha, value %.0f, charged %.0f.",
                    farmId, count, hectares, value, amount)
                if EconomySettings.economy.notifications then
                    Notifier.send(farmId, "ao_msg_grundsteuer", { { Notifier.MONEY, amount }, { Notifier.DECIMAL, hectares } })
                end
            end)
    end
end
