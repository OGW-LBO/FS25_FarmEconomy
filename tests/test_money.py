"""Runs helpers, taxes, prices and the safety brake through the bookings of the game."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from harness import run_tests

TEAM = """
EconomySettings.helper.randomAvailability = false
tractor = addVehicle(11, 1)
seeder = addVehicle(12, 1, { isTool = true, spec_sowingMachine = {}, name = "Seeder" })
attach(seeder, tractor)
own = addVehicle(13, 1, { name = "Own tractor" })
bookings = {}
"""
NO_BRAKE = "EconomySettings.economy.brakeEnabled = false EconomySettings.economy.interestEnabled = false "

TESTS = [
    ("hourly wage follows the wage level", TEAM + """
        EconomySettings.helper.wageLevel = 2
        local job = newJob(tractor)
        g_currentMission.aiSystem:startJob(job, 1)
        job:updateCost(1000)
        return near(sumOf("wagePayment", 1), -16)"""),
    ("fixed price is paid once per job, also with two helpers", TEAM + """
        EconomySettings.helper.paymentMode = 1
        local a, b = newJob(tractor), newJob(own)
        g_currentMission.aiSystem:startJob(a, 1)
        g_currentMission.aiSystem:startJob(b, 1)
        for _ = 1, 20 do a:updateCost(1000) b:updateCost(1000) end
        if sumOf("wagePayment") ~= 0 then return "wage was booked" end
        g_messageCenter:publish(MessageType.AI_JOB_STOPPED, a, newMessage(AIMessageType.OK))
        g_messageCenter:publish(MessageType.AI_JOB_STOPPED, b, newMessage(AIMessageType.ERROR))
        return near(sumOf("wagePayment", 1), -500) and #notifications == 4"""),
    ("a job the player stops costs nothing with a fixed price", TEAM + """
        EconomySettings.helper.paymentMode = 1
        local job = newJob(tractor)
        g_currentMission.aiSystem:startJob(job, 1)
        g_messageCenter:publish(MessageType.AI_JOB_STOPPED, job, newMessage(AIMessageType.OK, true))
        return sumOf("wagePayment") == 0"""),
    ("no helper at a price far below the market", TEAM + """
        local settings = EconomySettings.helper
        settings.randomAvailability, settings.wageLevel = true, 0
        settings.marketMin, settings.marketMax = 2, 2
        return g_currentMission.aiSystem:startJob(newJob(tractor), 1) == nil and #activeJobs == 0"""),
    ("supplies are free for the helper and its implements", TEAM + """
        g_currentMission.aiSystem:startJob(newJob(tractor), 1)
        SowingMachine.onEndWorkAreaProcessing(seeder)
        tractor.helperBuysFuel = true
        Motorized.updateConsumers(tractor, 1000)
        return #bookings == 0"""),
    ("own purchases cost money while a helper works", TEAM + """
        g_currentMission.aiSystem:startJob(newJob(tractor), 1)
        Sprayer.getExternalFill(own)
        g_currentMission:addMoney(-300, 1, MoneyType.PURCHASE_FUEL, true)
        ConsumableRefillEvent.run({ object = seeder })
        return sumOf("purchaseFertilizer") == -70 and sumOf("purchaseFuel") == -300 and sumOf("purchaseConsumables") == -200"""),
    ("wrapped functions keep all their results", TEAM + """
        local a, b = Sprayer.getExternalFill(own)
        return a == 5 and b == 10 and BookingContext.vehicle == nil"""),
    ("farms without players are left alone", """
        g_currentMission:addMoney(1000, 3, MoneyType.HARVEST_INCOME, true)
        return farms[3].money == 901000"""),
    ("crops and products bring less, milk stays", """
        g_currentMission:addMoney(1000, 1, MoneyType.HARVEST_INCOME, true)
        g_currentMission:addMoney(1000, 1, MoneyType.SOLD_PRODUCTS, true)
        g_currentMission:addMoney(1000, 1, MoneyType.SOLD_MILK, true)
        return farms[1].money == 502500"""),
    ("fleet tax per month with discount for idle and sheltered machines", NO_BRAKE + """
        local a, b = addVehicle(11, 1), addVehicle(2, 1, { operatingTime = 36000000 })
        local value = FleetTax.getValue(a)
        nextMonth()
        local first = sumOf("vehicleRunningCost", 1)
        if not near(first, -(value * 0.05 / 12 * 1.7), 0.1) then return first end
        bookings = {}
        a.operatingTime = a.operatingTime + 120000
        nextMonth()
        local share = 1 + 0.5 * 0.7
        return near(sumOf("vehicleRunningCost", 1), -(FleetTax.getValue(a) * 0.05 / 12 + FleetTax.getValue(b) * 0.05 / 12 * 0.35), 0.5) or sumOf("vehicleRunningCost", 1)"""),
    ("new machines are free for the grace period", NO_BRAKE + """
        addVehicle(11, 1, { age = 2 })
        nextMonth()
        return sumOf("vehicleRunningCost") == 0"""),
    ("yearly bill only counts the months that have passed", NO_BRAKE + """
        EconomySettings.fleet.billingMode = 1
        local a = addVehicle(11, 1)
        for _ = 1, 8 do nextMonth() end
        if #bookings ~= 0 then return "billed too early" end
        local perMonth = FleetTax.getMonthlyCosts(a)
        nextMonth()
        return environment.currentPeriod == 1 and near(sumOf("vehicleRunningCost"), -9 * perMonth, 0.5) or sumOf("vehicleRunningCost")"""),
    ("property tax counts land without a price by its area", NO_BRAKE + """
        EconomySettings.economy.propertyTaxEnabled = true
        nextMonth()
        return near(sumOf("propertyMaintenance", 1), -(240000 + 5 * 20000) * 0.02 / 12) and near(sumOf("propertyMaintenance", 2), -100000 * 0.02 / 12)"""),
    ("both taxes share the daily budget in proportion", """
        local settings = EconomySettings.economy
        settings.propertyTaxEnabled, settings.brakeCushion, settings.pricesEnabled = true, 0, false
        addVehicle(11, 1, { price = 2000000 })
        g_currentMission:addMoney(1000, 1, MoneyType.HARVEST_INCOME, true)
        nextMonth()
        local fleet, land = -sumOf("vehicleRunningCost", 1), -sumOf("propertyMaintenance", 1)
        return near(fleet + land, 250) and fleet > land and land > 0 and SafetyBrake.getLastCapping(1).reason == "budget" """),
    ("below the minimum balance nothing is charged", """
        farms[1].money = 40000
        addVehicle(11, 1)
        nextMonth()
        return sumOf("vehicleRunningCost", 1) == 0 and farms[1].money == 40000"""),
    ("a big balance lifts the daily budget", """
        addVehicle(11, 1)
        g_currentMission:addMoney(10, 1, MoneyType.SOLD_MILK, true)
        nextMonth()
        return sumOf("vehicleRunningCost", 1) < -100"""),
    ("interest in two tiers on balance minus loan", """
        EconomySettings.economy.interestEnabled = true
        farms[2].money = 1500000
        nextMonth()
        return near(farms[2].money - 1500000, math.floor((500000 + 500000) * 0.02 / 12 + 0.5))"""),
    ("price automation moves the factor after twelve months", NO_BRAKE + """
        nextMonth()
        for _ = 1, 12 do
            g_currentMission:addMoney(100000, 1, MoneyType.HARVEST_INCOME, true)
            nextMonth()
        end
        return near(EconomySettings.economy.priceCrops, 0.7) and PriceAutomation.lastResult > 50000"""),
    ("several months at once are handled once", NO_BRAKE + """
        addVehicle(11, 1)
        g_messageCenter:publish(MessageType.PERIOD_CHANGED)
        frames(3)
        return #bookings == 0"""),
    ("twine, net and film follow the settings at once and only once", """
        local baler = addVehicle(11, 1, { spec_baler = { baleTypes = { { isRoundBale = true, consumableUsage = 2 }, { consumableUsage = 3 } } } })
        local wrapper = addVehicle(12, 1, { spec_baleWrapper = { roundBaleWrapper = { allowedBaleTypes = { { wrapUsage = 1 } } }, squareBaleWrapper = { allowedBaleTypes = {} } } })
        Baler.onPostLoad(baler) Baler.onPostLoad(baler) BaleWrapper.onPostLoad(wrapper)
        local types = baler.spec_baler.baleTypes
        if types[1].consumableUsage ~= 10 or types[2].consumableUsage ~= 15 then return "wrong at the start" end
        EconomySettings.change({ { "economy", "usageNet", 2 }, { "economy", "usageWrap", 1 } })
        return types[1].consumableUsage == 4 and types[2].consumableUsage == 15 and wrapper.spec_baleWrapper.roundBaleWrapper.allowedBaleTypes[1].wrapUsage == 1"""),
    ("production speed scales cycles and costs and goes back", """
        EconomySettings.change({ { "economy", "productionEnabled", true }, { "economy", "productionFactor", 4 }, { "economy", "productionCostMode", 1 } })
        if production.cyclesPerMonth ~= 400 or production.costsPerActiveMonth ~= 100 then return "factor for all" end
        ProductionSpeed.setSingle(productionPoint, 2)
        if production.cyclesPerMonth ~= 200 then return "single factor" end
        EconomySettings.change({ { "economy", "productionEnabled", false } })
        return production.cyclesPerMonth == 100 and near(production.costsPerActiveMonth, 50)"""),
    ("a new production gets the factor", """
        EconomySettings.change({ { "economy", "productionEnabled", true }, { "economy", "productionFactor", 2 } })
        local new = { cyclesPerMonth = 10 }
        local added = g_currentMission.productionChainManager:addProductionPoint({ ownerFarmId = 1, owningPlaceable = { getUniqueId = function() return "b" end }, productions = { new } })
        return added == true and new.cyclesPerMonth == 20"""),
    ("repairs get more expensive with use and are counted", """
        local a = addVehicle(11, 1, { damage = 0.5 })
        a.operatingTime = 100 * 3600000
        local price = a:getRepairPrice()
        if not near(price, 5000 * 1.1 * 1.6) then return price end
        a:repairVehicle()
        return near(sumOf("vehicleRepair"), -price) and a.repairHistory.numRepairs == 1 and near(a.repairHistory.totalCosts, price)
            and near(a.machineAccount.total.repair, price)"""),
    ("fuel factors leave the consumer as it was", """
        local settings = EconomySettings.economy
        settings.fuelEnabled, settings.fuelFactorRoad = true, 3
        local a = addVehicle(11, 1)
        Motorized.updateConsumers(a, 1000)
        return near(a.burnt, 0.01 * 3 / 1.5, 0.0001) and a.spec_motorized.consumers[1].usage == 0.00001"""),
]

if __name__ == "__main__":
    sys.exit(run_tests(TESTS))
