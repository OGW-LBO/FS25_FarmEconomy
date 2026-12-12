"""Saves and loads a game and takes over savegames and settings of version 1.4."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from harness import new_game, read_xml, run_tests, start

ACTIVITY = """
tractor = addVehicle(11, 1)
g_currentMission:addMoney(5000, 1, MoneyType.HARVEST_INCOME, true)
g_currentMission:addMoney(-20, 1, MoneyType.PURCHASE_FUEL, true)
g_currentMission:addMoney(7000, 2, MoneyType.SOLD_MILK, true)
EconomySettings.change({ { "economy", "priceCrops", 0.6 }, { "fleet", "billingMode", 1 }, { "helper", "onlyOnSuccess", false }, { "economy", "productionEnabled", true } })
ProductionSpeed.setSingle(productionPoint, 3)
nextMonth()
g_currentMission:addMoney(4000, 1, MoneyType.HARVEST_INCOME, true)
"""


def restart(lua, side="host", change=""):
    """Starts a new game with the files of the last one."""
    files = {path: dict(data.items()) for path, data in lua.globals().files.items()}
    for path, text in lua.globals().textFiles.items():
        if path.endswith(".xml"):
            files[path] = read_xml(text)
    game = new_game(side, "", False)
    for path, data in files.items():
        game.globals().files[path] = game.table_from(data)
    game.execute(change)
    start(game)
    return game


def test_round_trip():
    """everything is there again after saving and loading"""
    first = new_game("host", "", True)
    first.execute(ACTIVITY + "FSCareerMissionInfo.saveToXMLFile() frames(200)")
    second = restart(first, "host", "environment.currentPeriod = 5 environment.currentMonotonicDay = 41")
    for expression in (
            "EconomySettings.economy.priceCrops", "EconomySettings.fleet.billingMode", "EconomySettings.helper.onlyOnSuccess",
            "#CashBook.rows", "CashBook.getGroupSum(1, 'ernte', 3)", "CashBook.getCategorySum(2, 'soldMilk', 3)",
            "SafetyBrake.getDailyIncome(1)", "FleetTaxBilling.monthsSinceBill", "ProductionSpeed.getSingle(productionPoint)",
            "production.cyclesPerMonth", "PriceAutomation.isStarted", "AnnualReport.createPacket(1).groups[1].now"):
        before, after = first.eval(expression), second.eval(expression)
        assert before == after and before is not None, "%s: %s -> %s" % (expression, before, after)
    second.execute('addVehicle(11, 1, nil, { key = "x", xmlFile = XMLFile.create("", "a") })')
    assert second.eval("#bookings") == 0, "a booking without a reason"


def test_missed_month():
    """a month that changed between two sessions is caught up once"""
    first = new_game()
    first.execute("FSCareerMissionInfo.saveToXMLFile()")
    second = restart(first, "host", "environment.currentPeriod = 5 EconomySettings.economy.brakeEnabled = false addVehicle(11, 1)")
    count = second.eval("#bookings")
    second.execute("frames(5)")
    assert count == 1 and second.eval("#bookings") == 1, count


def test_machine_account():
    """account and repairs of a machine survive saving"""
    lua = new_game()
    result = lua.execute("""
        local a = addVehicle(11, 1, { damage = 0.4 })
        a:repairVehicle()
        MachineAccounts.bookCost(a, "wages", 50)
        MachineAccounts.bookFuel(a, FillType.DIESEL, 10, 20)
        local xml = XMLFile.create("", "v")
        MachineAccountSpec.saveToXMLFile(a, xml, "v.car." .. MachineAccountSpec.NAME)
        RepairEconomicsSpec.saveToXMLFile(a, xml, "v.car." .. RepairEconomicsSpec.NAME)
        for path in pairs(xml.data) do
            local known = string.gsub(string.gsub(path, "^v%.car", "vehicles.vehicle(?)"), "%.konto", ".konto(?)")
            known = string.gsub(string.gsub(string.gsub(known, "%(%?%)%(%d+%)", "(?)"), "%.kraftstoff", ".kraftstoff(?)"), "%(%?%)%(%d+%)", "(?)")
            if not Vehicle.xmlSchemaSavegame.paths[known] then return "not in the schema: " .. known end
        end
        local b = addVehicle(12, 1, nil, { key = "v.car", xmlFile = xml })
        return b.machineAccount.total.wages == 50 and b.machineAccount.years[3].fuel.DIESEL.liters == 10
            and b.repairHistory.numRepairs == 1 and b.machineAccount.total.repair == a.machineAccount.total.repair""")
    assert result is True, result


LEGACY = """
files["settings/settings.xml"] = { ["settings.ao#preisFruechte"] = 0.55, ["settings.ao.preisFruechte"] = 0.55, ["settings.ao.karenzTage"] = 60,
    ["settings.fuhrpark.taxRatePerYear"] = 0.04, ["settings.helfer.aktiv"] = false, ["settings.reparatur.faktorMax"] = 2.5 }
files["profile/savegame1/FS25_FarmEconomy.xml"] = { ["agrarOekonomie.grundsteuer#initialisiert"] = true, ["agrarOekonomie.grundsteuer#lastDay"] = 40,
    ["agrarOekonomie.grundsteuer#lastPeriod"] = 4, ["agrarOekonomie.grundsteuer#tageAkku"] = 0 }
files["profile/savegame1/FS25_FleetTax.xml"] = { ["fuhrparkSteuer.state#monateSeitJahr"] = 5 }
"""


def test_legacy_settings():
    """the global settings are taken over once and then belong to the savegame"""
    first = new_game("host", LEGACY)
    assert first.eval("EconomySettings.economy.priceCrops") == 0.55
    assert first.eval("EconomySettings.economy.graceMonths") == 3
    assert first.eval("EconomySettings.fleet.taxRatePerYear") == 0.04
    assert first.eval("EconomySettings.helper.isActive") is False
    assert first.eval("EconomySettings.repair.factorMax") == 2.5
    assert first.eval("FleetTaxBilling.monthsSinceBill") == 5
    assert first.eval("#bookings") == 0
    first.execute('EconomySettings.change({ { "economy", "priceCrops", 0.9 } }) FSCareerMissionInfo.saveToXMLFile()')
    second = restart(first)
    assert second.eval("EconomySettings.economy.priceCrops") == 0.9
    assert second.eval('files["settings/settings.xml"]["settings.ao.preisFruechte"]') == 0.55, "the old file was changed"


def test_never_saved():
    """a new game without a savegame folder runs and writes nothing"""
    lua = new_game("host", "g_currentMission.missionInfo.savegameDirectory = nil")
    lua.execute(ACTIVITY + "commands.aoKassenbuch() commands.aoFuhrparkExport() frames(100)")
    paths = [p for p in list(lua.globals().files.keys()) + list(lua.globals().textFiles.keys()) if "savegame" in p or "Kassenbuch" in p]
    assert paths == [], paths


def test_second_mission():
    """leaving and loading another savegame starts clean"""
    lua = new_game()
    lua.execute(ACTIVITY + 'call("deleteMap")')
    assert lua.eval("next(commands) == nil and #CashBook.rows == 0"), "something is left"
    assert lua.eval("#subscriptions") == 0, "subscriptions are left"
    lua.execute('g_currentMission.missionInfo.savegameDirectory = "profile/savegame2" call("loadMap") frames(2)')
    assert lua.eval("EconomySettings.economy.priceCrops") == 0.75
    assert lua.eval("production.cyclesPerMonth") == 100, "production keeps the old speed"


if __name__ == "__main__":
    sys.exit(run_tests([test_round_trip, test_missed_month, test_machine_account, test_legacy_settings, test_never_saved, test_second_mission]))
