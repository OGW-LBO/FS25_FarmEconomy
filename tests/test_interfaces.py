"""Lets the real code of Farm Overview and Coworker HUD read the values of this mod.

Both mods are looked for next to this one, without them only the names are checked."""
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from harness import ROOT, new_game, read, run_tests, to_python

OVERVIEW = os.path.join(ROOT, "..", "FS25_FarmOverview", "scripts")
HUD = os.path.join(ROOT, "..", "..", "MitspielerHUD", "MitspielerHUD.lua")
SETUP = "g_currentMission:addMoney(5000, 1, MoneyType.HARVEST_INCOME, true) g_currentMission:addMoney(-900, 1, MoneyType.VEHICLE_REPAIR, true)"


def test_farm_overview():
    """Farm Overview shows the report"""
    if not os.path.isdir(OVERVIEW):
        return
    lua = new_game()
    lua.execute(SETUP)
    lua.execute("FS25_FarmEconomy = setmetatable({}, { __index = _G })")
    for name in ("OverviewFormat", "ModEnvironment", "FinanceBridge"):
        lua.execute(read(os.path.join(OVERVIEW, name + ".lua")))
    assert lua.eval("FinanceBridge.isAvailable()")
    lua.execute("FinanceBridge.request()")
    rows = to_python(lua.eval("FinanceBridge.getRows()"))
    texts = [row["cells"][0]["t"].strip() + "=" + row["cells"][1]["t"] for row in rows if "cells" in row]
    sections = [row["section"] for row in rows if "section" in row]
    assert len(texts) > 12 and len(sections) == 4, (texts, sections)
    assert not any("Missing" in text or "%" in text for text in texts + sections), (texts, sections)
    assert any(text.endswith("=3750 EUR") for text in texts) and any(text.endswith("=-900 EUR") for text in texts), texts


def test_coworker_hud():
    """Coworker HUD receives liters, mode and text"""
    lua = new_game("host", "g_modIsLoaded.FS25_CoworkerHUD = true")
    lua.execute("EconomySettings.economy.fuelEnabled, EconomySettings.economy.fuelDisplay = true, true tractor = addVehicle(11, 1)")
    liters, is_working, mode, text = lua.eval("DieselVerbrauch.getAnzeige(tractor)")
    assert liters > 0 and isinstance(is_working, bool) and "Missing" not in mode and text.endswith("l/h"), (liters, mode, text)
    assert lua.eval("DieselVerbrauch.getAnzeige(nil)") is None
    game, changed = lua.eval("DieselVerbrauch.berechneLiterJeStunde(tractor, true)")
    assert game > 0 and changed > 0
    if os.path.isfile(HUD):
        source = read(HUD)
        assert set(re.findall(r"env\.(DieselVerbrauch\.\w+)\(", source)) <= {"DieselVerbrauch.getAnzeige"}


def test_names():
    """the names other mods use are still there"""
    lua = new_game()
    for name in ("AOBericht.GRUPPEN", "AOBericht.STAND", "AOBericht.anfordern", "AOBericht.monatsName", "AOSettingsPage.getText",
                 "AgrarOekonomie.formatGeld", "DieselVerbrauch.getAnzeige", "DieselVerbrauch.berechneLiterJeStunde"):
        assert lua.eval(name) is not None, name
    lua.execute(SETUP + " AOBericht.anfordern()")
    assert set(to_python(lua.eval("AOBericht.paket"))) == {"von", "bis", "stand", "standVorjahr", "standVergleich", "vergleich", "gruppen"}


if __name__ == "__main__":
    sys.exit(run_tests([test_farm_overview, test_coworker_hud, test_names]))
