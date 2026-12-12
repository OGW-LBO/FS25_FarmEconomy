"""Checks the cash book, the annual report and the machine accounts."""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from harness import new_game, read_xml, run_tests, start

SAVEGAME = "profile/savegame1/"
BOOK = SAVEGAME + "FS25_FarmEconomy_Kassenbuch."


def test_large_book():
    """10,000 rows are saved fast, the page is spread over frames, loading keeps them"""
    lua = new_game()
    lua.execute("""
        files["profile/savegame1/farms.xml"] = {}
        for i = 1, 12000 do
            if i % 100 == 0 then environment.currentPeriod = environment.currentPeriod % 12 + 1 end
            if i % 1200 == 0 then environment.currentYear = environment.currentYear + 1 end
            g_currentMission:addMoney(i % 3 == 0 and -100 - i or 100 + i, i % 2 + 1, MoneyType.SOLD_MILK, true)
        end""")
    rows = lua.eval("#CashBook.rows")
    assert 9500 <= rows <= 10000, rows
    began = time.time()
    lua.execute("CashBookStorage.save()")
    took = time.time() - began
    assert took < 1, "saving took %.2f s" % took
    pages = [p for p in lua.globals().textFiles.keys() if p.endswith("html")]
    assert pages == [], "the page was written at once"
    frames = 0
    while lua.eval("FrameQueue.isRunning('cashBookPage')"):
        lua.execute("frames(1)")
        frames += 1
        assert frames < 5000, "the page never ends"
    assert frames > 1, frames
    assert len(lua.globals().textFiles[BOOK + "html"]) > 10000
    csv = lua.globals().textFiles[BOOK + "csv"].split("\n")
    assert len(csv) == rows + 2 and csv[0].startswith("Jahr;Monat;Tag;Zeit;Hof;Gruppe;Kategorie;Text;Betrag;Kontostand;Art")

    second = new_game("host", "", False)
    second.globals().files[BOOK + "xml"] = second.table_from(read_xml(lua.globals().textFiles[BOOK + "xml"]))
    second.execute("environment.currentYear = %d" % lua.eval("environment.currentYear"))
    start(second)
    assert second.eval("#CashBook.rows") == rows
    assert second.eval("CashBook.rows[1].amount") == lua.eval("CashBook.rows[1].amount")


def test_special_characters():
    """names with special characters do not break the files"""
    lua = new_game()
    lua.execute("""
        EconomySettings.economy.cashBookThreshold = 1
        local a = addVehicle(11, 1, { name = 'Gr\\195\\182 & <S>"n";', damage = 0.5 })
        a:repairVehicle()
        FSCareerMissionInfo.saveToXMLFile()""")
    values = read_xml(lua.globals().textFiles[BOOK + "xml"])
    assert "Grö & <S>\"n\";" in values.values(), values
    rows = lua.globals().textFiles[BOOK + "csv"].strip().split("\n")
    assert len({row.count(";") for row in rows}) == 1, rows


TESTS = [
    test_large_book,
    test_special_characters,
    ("small and frequent bookings become one row per day", """
        for _ = 1, 50 do g_currentMission:addMoney(-2, 1, MoneyType.PURCHASE_FUEL, true) end
        if #CashBook.rows ~= 0 then return "rows at once" end
        nextDay() frames(1)
        return #CashBook.rows == 1 and CashBook.rows[1].isSum and near(CashBook.rows[1].amount, -100)"""),
    ("the wage of a job is one row with its vehicle", """
        EconomySettings.helper.randomAvailability = false
        local tractor = addVehicle(11, 1)
        local job = newJob(tractor)
        g_currentMission.aiSystem:startJob(job, 1)
        for _ = 1, 500 do job:updateCost(1000) end
        g_messageCenter:publish(MessageType.AI_JOB_STOPPED, job, newMessage(AIMessageType.OK))
        local rows = 0
        for _, row in ipairs(CashBook.rows) do if row.vehicle == "Tractor 11" then rows = rows + 1 end end
        return rows == 1 and near(tractor.machineAccount.total.wages, -sumOf("wagePayment"), 0.1)"""),
    ("a deleted farm leaves nothing behind", """
        g_currentMission:addMoney(5000, 2, MoneyType.SOLD_MILK, true)
        g_currentMission:addMoney(5000, 1, MoneyType.SOLD_MILK, true)
        farms[2] = nil
        g_messageCenter:publish(MessageType.FARM_DELETED, 2)
        return #CashBook.rows == 1 and CashBook.months[2] == nil and SafetyBrake.getDailyIncome(2) == 0"""),
    ("the switched off cash book writes nothing", """
        EconomySettings.change({ { "economy", "cashBookEnabled", false } })
        g_currentMission:addMoney(5000, 1, MoneyType.SOLD_MILK, true)
        return #CashBook.rows == 0"""),
    ("every console command answers", """
        currentVehicle = addVehicle(11, 1)
        local names = {}
        for name in pairs(commands) do table.insert(names, name) end
        for _, name in ipairs({ "aoStatus", "aoConfig", "aoReload", "aoAutoBilanz", "aoGeldarten", "aoKassenbuch", "aoMaschinen", "aoMaschinenListe",
                "aoFuhrparkExport", "aoSprit", "aoSpritMessen", "aoProdDump", "fsStatus", "fsVehicle", "fsConfig", "fsReloadConfig", "roStatus",
                "roConfig", "roReloadConfig", "hlStatus", "hlConfig", "hlReload", "hlTest", "hlDebug", "hlDumpMoney", "hlMenu" }) do
            if commands[name] == nil then return "missing " .. name end
            local answer = commands[name]()
            if type(answer) ~= "string" or answer == "" then return "no answer from " .. name end
        end
        return #warnings == 0"""),
]

if __name__ == "__main__":
    sys.exit(run_tests(TESTS))
