"""Sends the events between a dedicated server and clients and checks the rights."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from harness import deliver, new_game, run_tests, to_python

FLEET = """
addVehicle(11, 1, { name = "North tractor" }) addVehicle(12, 1, { isTool = true, name = "North seeder" })
addVehicle(21, 2, { name = "South tractor" })
"""
ACTIVITY = """
g_currentMission:addMoney(5000, 1, MoneyType.HARVEST_INCOME, true)
g_currentMission:addMoney(-900, 1, MoneyType.VEHICLE_REPAIR, true)
g_currentMission:addMoney(7000, 2, MoneyType.SOLD_MILK, true)
"""
CONNECTIONS = {1: "clientNorth", 2: "clientSouth", 3: "clientAdmin"}


def new_pair():
    server = new_game("dedicated", FLEET)
    client = new_game("client", FLEET)
    server.execute(ACTIVITY)
    for name in CONNECTIONS.values():
        server.globals()[name].sent = server.table()
    client.globals().toServer.sent = client.table()
    return server, client


def ask(server, client, who=1):
    """Carries the questions of a client to the server and the answers back."""
    connection = server.globals()[CONNECTIONS[who]]
    to_server = client.globals().toServer
    asked = deliver(client, to_server.sent, to_server, server, connection)
    return asked, deliver(server, connection.sent, connection, client, to_server)


REQUESTS = {
    "AnnualReport.packets": "AnnualReport.request(%d)",
    "ChargesOverview.packets": "ChargesOverview.request(%d)",
    "CashBook.packets": "CashBook.request(%d, 0)",
    "MachineReport.packets": "MachineReport.request(%d, MachineReport.YEAR)",
}


def test_own_farm():
    """a player receives the numbers of the own farm as the server has them"""
    server, client = new_pair()
    for packets, request in REQUESTS.items():
        client.execute(request % 1)
        asked, answers = ask(server, client)
        assert len(answers) == 1, (request, answers)
        assert client.eval("%s[1] ~= nil" % packets), packets
    for expression in ("CashBook.packets[1].numRows", "CashBook.packets[1].rows[1].amount", "#MachineReport.packets[1].entries"):
        assert client.eval(expression) is not None, expression
    assert client.eval("CashBook.packets[1].numRows") == 2
    assert client.eval("#MachineReport.packets[1].entries") == 2
    assert client.eval("MachineReport.packets[1].entries[1].vehicle.name") == "North tractor"
    server_report, client_report = to_python(server.eval("AnnualReport.createPacket(1)")), to_python(client.eval("AnnualReport.packets[1]"))
    for group, received in zip(server_report["groups"], client_report["groups"]):
        assert abs(group["now"] - received["now"]) < 0.01, (group, received)


def test_other_farm():
    """another farm stays hidden, also when a client asks for it directly"""
    server, client = new_pair()
    for packets, request in list(REQUESTS.items()) + [("FleetExport.none", "FarmDataRequest.send(FarmDataRequest.FLEET_EXPORT, %d)")]:
        client.execute(request % 2)
        asked, answers = ask(server, client)
        assert asked == ["FarmDataRequestEvent"] and answers == [], (request, answers)
        client.execute(request % 99)
        assert ask(server, client)[1] == [], request
    client.execute("g_client:getServerConnection():sendEvent(FarmDataRequestEvent.new(77, 1, 0))")
    assert ask(server, client)[1] == []


def test_admin():
    """an admin sees every farm"""
    server, client = new_pair()
    for packets, request in REQUESTS.items():
        client.execute(request % 2)
        assert len(ask(server, client, 3)[1]) == 1, request
        assert client.eval("%s[2] ~= nil" % packets), packets
    assert client.eval("AOBericht.paket") is None, "the report of another farm reached Farm Overview"


def test_settings_rights():
    """only admins change settings, others get the old value back"""
    server, client = new_pair()
    client.execute('g_client:getServerConnection():sendEvent(EconomySettingsRequestEvent.new())')
    ask(server, client)
    client.execute('EconomySettings.economy.priceCrops = 0.2 toServer:sendEvent(EconomySettingsEvent.new({ SettingDefinitions.get("economy", "priceCrops") }))')
    _, answers = ask(server, client, 1)
    assert server.eval("EconomySettings.economy.priceCrops") == 0.75, "a player changed the settings"
    assert answers == ["EconomySettingsEvent"] and abs(client.eval("EconomySettings.economy.priceCrops") - 0.75) < 0.001
    client.execute('EconomySettings.economy.priceCrops = 0.5 toServer:sendEvent(EconomySettingsEvent.new({ SettingDefinitions.get("economy", "priceCrops") }))')
    ask(server, client, 3)
    assert server.eval("EconomySettings.economy.priceCrops") == 0.5


def test_bad_values():
    """values out of range do not reach the game"""
    server, client = new_pair()
    client.execute('EconomySettings.economy.priceCrops = -50 toServer:sendEvent(EconomySettingsEvent.new({ SettingDefinitions.get("economy", "priceCrops") }))')
    ask(server, client, 3)
    value = server.eval("EconomySettings.economy.priceCrops")
    assert 0 <= value <= 2, value
    client.execute('EconomySettings.economy.priceCrops = 0/0 toServer:sendEvent(EconomySettingsEvent.new({ SettingDefinitions.get("economy", "priceCrops") }))')
    ask(server, client, 3)
    value = server.eval("EconomySettings.economy.priceCrops")
    assert value == value and 0 <= value <= 2, value


def test_all_settings():
    """a joining player receives every setting"""
    server, client = new_pair()
    server.execute('EconomySettings.change({ { "economy", "priceCrops", 0.6 }, { "helper", "wageLevel", 2 }, { "repair", "factorMax", 3 }, { "fleet", "enabled", false } })')
    client.execute("toServer:sendEvent(EconomySettingsRequestEvent.new())")
    _, answers = ask(server, client)
    assert "EconomySettingsEvent" in answers, answers
    different = [i for i in range(1, server.eval("#SettingDefinitions.LIST") + 1)
                 if not client.eval("function(i, v) local a = EconomySettings.getValue(SettingDefinitions.LIST[i]) "
                                    "return a == v or type(a) == 'number' and math.abs(a - v) < 0.001 * math.max(1, math.abs(v)) end")
                 (i, server.eval("function(i) return EconomySettings.getValue(SettingDefinitions.LIST[i]) end")(i))]
    assert different == [], different


def test_messages():
    """messages reach only the players of the farm, in their language"""
    server, client = new_pair()
    server.execute("EconomySettings.economy.brakeEnabled = false nextMonth()")
    north, south = server.eval("#clientNorth.sent"), server.eval("#clientSouth.sent")
    assert north >= 1 and south >= 1, (north, south)
    server.execute('for _, c in ipairs({ clientNorth, clientSouth }) do c.sent = {} end Notifier.send(2, "ao_sec_zins")')
    assert server.eval("#clientNorth.sent") == 0 and server.eval("#clientSouth.sent") == 1
    client.execute('texts.ao_sec_zins = "Zinsen" notifications = {}')
    connection = server.globals().clientSouth
    deliver(server, connection.sent, connection, client, client.globals().toServer)
    assert client.eval("notifications[1]") == "Zinsen"


def test_client_is_passive():
    """a client books nothing and writes no savegame"""
    client = new_game("client", FLEET)
    client.execute("bookings = {} nextMonth() nextDay() FSCareerMissionInfo.saveToXMLFile() frames(500)")
    assert client.eval("#bookings") == 0
    assert [p for p in client.globals().files.keys() if "savegame" in p] == []


def test_idle_discount():
    """the discount for idle machines is the same on server and client"""
    server, client = new_pair()
    server.execute("EconomySettings.economy.brakeEnabled = false nextMonth() clientNorth.sent = {}")
    client.execute("ChargesOverview.request(1)")
    ask(server, client)
    ours = server.eval("ChargesOverview.createPacket(1)")
    theirs = client.eval("ChargesOverview.packets[1]")
    a, b = to_python(ours), to_python(theirs)
    for key, value in a.items():
        if isinstance(value, (int, float)) and not isinstance(value, bool):
            assert abs(value - b[key]) <= 0.001 * max(1, abs(value)), (key, value, b[key])


def test_fleet_export():
    """the export runs over several frames and reaches the players of the farm"""
    server, client = new_pair()
    server.execute("FleetExport.run()")
    assert not any("Hof_01" in p for p in server.globals().files.keys()), "written at once"
    server.execute("frames(20)")
    files = list(server.globals().files.keys()) + list(server.globals().textFiles.keys())
    for name in ("Fuhrpark/savegame1/Hof_01.xml", "Fuhrpark/savegame1/Hof_02.html"):
        assert any(p.endswith(name) for p in files), (name, files)
    connection = server.globals().clientNorth
    assert "FleetExportEvent" in deliver(server, connection.sent, connection, client, client.globals().toServer)
    files = list(client.globals().files.keys())
    assert any(p.endswith("Fuhrpark/Mehrspieler/Hof_01.xml") for p in files) and not any("Hof_02" in p for p in files), files
    data = dict(next(v for k, v in server.globals().files.items() if k.endswith("Hof_01.xml")).items())
    received = dict(next(v for k, v in client.globals().files.items() if k.endswith("Hof_01.xml")).items())
    assert data["farmEconomyFuhrpark.fahrzeuge#anzahl"] == 2
    different = [(k, v, received.get(k)) for k, v in data.items()
                 if received.get(k) != v and not (isinstance(v, float) and abs(v - (received.get(k) or 0)) < 0.2)]
    assert different == [], different


if __name__ == "__main__":
    sys.exit(run_tests([test_own_farm, test_other_farm, test_admin, test_settings_rights, test_bad_values, test_all_settings,
                        test_messages, test_client_is_passive, test_idle_discount, test_fleet_export]))
