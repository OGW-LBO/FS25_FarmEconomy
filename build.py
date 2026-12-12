"""Checks and packs the mod.

Usage: py -I build.py [--no-tests]

Needs lupa for the Lua compiler and the tests. The check against the schema of the game needs
lxml and the installed game, without them it is left out.
"""
import glob
import os
import re
import subprocess
import sys
import xml.etree.ElementTree as ET
import zipfile

NAME = "FS25_FarmEconomy.zip"
LANGUAGES = ("en", "de", "fr")
MAX_LINES = 450
SCHEMA = r"C:\Program Files (x86)\Farming Simulator 2025\shared\xml\schema\modDesc.xsd"

FILES = [
    "modDesc.xml",
    "icon_mod.dds",
    "gui/EconomyMenuPage.xml",
    "gui/FarmTablet.xml",
    "gui/HelperDialog.xml",
    "images/appCashBook.dds",
    "images/appCharges.dds",
    "images/appFleet.dds",
    "images/appOverview.dds",
    "images/arrowDown.dds",
    "images/arrowUp.dds",
    "images/hofpc.dds",
    "images/white.dds",
    "l10n/l10n_de.xml",
    "l10n/l10n_en.xml",
    "l10n/l10n_fr.xml",
    "scripts/core/ModEnvironment.lua",
    "scripts/core/FarmAccess.lua",
    "scripts/core/GameClock.lua",
    "scripts/core/Formatter.lua",
    "scripts/core/Notifier.lua",
    "scripts/core/NotificationEvent.lua",
    "scripts/core/ConsoleCommands.lua",
    "scripts/core/FrameQueue.lua",
    "scripts/core/SavegameStore.lua",
    "scripts/core/BookingContext.lua",
    "scripts/core/MoneyTypes.lua",
    "scripts/core/MoneyTypeFilter.lua",
    "scripts/core/FarmDataRequest.lua",
    "scripts/core/FarmDataRequestEvent.lua",
    "scripts/settings/SettingDefinitions.lua",
    "scripts/settings/EconomySettings.lua",
    "scripts/settings/SettingsStorage.lua",
    "scripts/settings/EconomySettingsEvent.lua",
    "scripts/settings/EconomySettingsRequestEvent.lua",
    "scripts/taxes/SafetyBrake.lua",
    "scripts/taxes/PropertyTax.lua",
    "scripts/taxes/SavingsInterest.lua",
    "scripts/taxes/SellingPrices.lua",
    "scripts/taxes/PriceAutomation.lua",
    "scripts/taxes/PriceAutomationEvent.lua",
    "scripts/taxes/FleetTax.lua",
    "scripts/taxes/FleetTaxBilling.lua",
    "scripts/helpers/HelperMarket.lua",
    "scripts/helpers/HelperBilling.lua",
    "scripts/reports/ReportGroups.lua",
    "scripts/reports/FarmSnapshot.lua",
    "scripts/reports/AnnualReport.lua",
    "scripts/reports/AnnualReportEvent.lua",
    "scripts/reports/ChargesOverview.lua",
    "scripts/reports/ChargesOverviewEvent.lua",
    "scripts/reports/CashBook.lua",
    "scripts/reports/CashBookEvent.lua",
    "scripts/reports/HtmlPage.lua",
    "scripts/reports/CashBookCharts.lua",
    "scripts/reports/CashBookPage.lua",
    "scripts/reports/CashBookStorage.lua",
    "scripts/repair/RepairEconomics.lua",
    "scripts/repair/RepairWorkshop.lua",
    "scripts/machines/MachineAccounts.lua",
    "scripts/machines/MachineReport.lua",
    "scripts/machines/MachineReportEvent.lua",
    "scripts/machines/FleetExportFields.lua",
    "scripts/machines/FleetExportRow.lua",
    "scripts/machines/FleetPage.lua",
    "scripts/machines/FleetExport.lua",
    "scripts/machines/FleetExportEvent.lua",
    "scripts/machines/BaleMaterialUsage.lua",
    "scripts/fuel/FuelUsage.lua",
    "scripts/fuel/FuelDisplay.lua",
    "scripts/production/ProductionSpeed.lua",
    "scripts/production/ProductionSpeedEvent.lua",
    "scripts/core/MoneyPipeline.lua",
    "scripts/gui/TabletView.lua",
    "scripts/gui/FarmTablet.lua",
    "scripts/gui/TabletStatus.lua",
    "scripts/gui/TabletHome.lua",
    "scripts/gui/TabletOverview.lua",
    "scripts/gui/TabletCashBook.lua",
    "scripts/gui/TabletFleet.lua",
    "scripts/gui/TabletMachineDetail.lua",
    "scripts/gui/TabletCharges.lua",
    "scripts/helpers/HelperDialog.lua",
    "scripts/gui/SettingRows.lua",
    "scripts/gui/EconomyMenuPage.lua",
    "scripts/gui/EconomyMenuTab.lua",
    "scripts/gui/InputActions.lua",
    "scripts/compat/PublicInterface.lua",
    "scripts/VehicleTypes.lua",
    "scripts/FarmEconomy.lua",
    "scripts/taxes/FleetTaxInfo.lua",
    "scripts/repair/RepairEconomicsSpec.lua",
    "scripts/machines/MachineAccountSpec.lua",
]

os.chdir(os.path.dirname(os.path.abspath(__file__)))


def find(pattern):
    return sorted(path.replace("\\", "/") for path in glob.glob(pattern, recursive=True))


def read(path):
    with open(path, encoding="utf-8") as file:
        return file.read()


def check_files():
    """The list above and the folders hold the same files."""
    found = [path for folder in ("gui", "images", "l10n", "scripts") for path in find(folder + "/**/*.*")]
    return ["not in both the list and the folders: " + path for path in sorted(set(found) ^ {path for path in FILES if "/" in path})]


def check_scripts(scripts):
    """All scripts are loaded, compile, stay short and only use plain characters."""
    from lupa import lua51

    errors = []
    root = ET.parse("modDesc.xml").getroot()
    listed = [node.get("filename") for tag in ("sourceFile", "specialization") for node in root.iter(tag)]
    if sorted(listed) != sorted(scripts):
        errors.append("scripts differ from modDesc.xml: " + ", ".join(sorted(set(listed) ^ set(scripts)) or ["listed twice"]))
    compile_lua = lua51.LuaRuntime().eval("function(code, name) local f, message = loadstring(code, name) return message end")
    for path in scripts:
        code = read(path)
        message = compile_lua(code, "=" + path)
        if message is not None:
            errors.append(message)
        if code.count("\n") > MAX_LINES:
            errors.append("%s has %d lines" % (path, code.count("\n")))
        if not code.isascii():
            errors.append("%s has special characters" % path)
    return errors


def check_texts(scripts):
    """Every language has the same texts with the same placeholders, every used text exists."""
    errors, texts = [], {}
    for language in LANGUAGES:
        nodes = list(ET.parse("l10n/l10n_%s.xml" % language).getroot().iter("text"))
        texts[language] = {node.get("name"): node.get("text") for node in nodes}
        if len(texts[language]) != len(nodes):
            errors.append("a text is listed twice in " + language)
    first = texts[LANGUAGES[0]]
    for language in LANGUAGES[1:]:
        for name in sorted(set(first) ^ set(texts[language])):
            errors.append("%s is not in every language" % name)
        for name in set(first) & set(texts[language]):
            if first[name].count("%s") != texts[language][name].count("%s"):
                errors.append("%s has other placeholders in %s" % (name, language))
    code = "\n".join(read(path) for path in scripts)
    xml = "\n".join(read(path) for path in ["modDesc.xml"] + find("gui/*.xml"))
    used = set(re.findall(r"\$l10n_(\w+)", xml)) | set(re.findall(r'"((?:ao|fs|ro|hl)_\w*[a-zA-Z0-9])"(?! \.\.)', code))
    errors += ["missing text " + name for name in sorted(used - set(first))]
    return errors


def check_gui(scripts):
    """Every callback of the pages exists."""
    code = "\n".join(read(path) for path in scripts)
    errors = []
    for path in find("gui/*.xml"):
        for name in sorted(set(re.findall(r'\bon[A-Z]\w*="(\w+)"', read(path)))):
            if re.search(r"[.:]%s\(" % name, code) is None:
                errors.append("%s: callback %s is missing" % (path, name))
    return errors


def check_schema():
    if not os.path.exists(SCHEMA):
        return []
    try:
        from lxml import etree
    except ImportError:
        return []
    schema = etree.XMLSchema(etree.parse(SCHEMA))
    schema.validate(etree.parse("modDesc.xml"))
    return ["modDesc.xml:%d %s" % (error.line, error.message) for error in schema.error_log]


def run_tests():
    errors = []
    for path in find("tests/test_*.py"):
        result = subprocess.run([sys.executable, "-I", "-B", path], capture_output=True, text=True, encoding="utf-8", errors="replace")
        lines = result.stdout.strip().split("\n")
        print("  %-28s %s" % (path, lines[-1]))
        if result.returncode != 0:
            errors += [line for line in lines if not line.startswith("ok")] + [result.stderr[-1500:]]
    return errors


def pack():
    if os.path.exists(NAME):
        os.remove(NAME)
    with zipfile.ZipFile(NAME, "w", zipfile.ZIP_DEFLATED) as archive:
        for path in FILES:
            archive.write(path, path)
    print("ZIP: %s, %d files, %.0f KB" % (NAME, len(FILES), os.path.getsize(NAME) / 1024))


def main():
    errors = check_files()
    if errors:
        raise SystemExit("\n".join(errors))
    for path in FILES:
        if path.endswith(".xml"):
            ET.parse(path)
    scripts = [path for path in FILES if path.endswith(".lua")]
    errors = check_scripts(scripts) + check_texts(scripts) + check_gui(scripts) + check_schema()
    if not errors and "--no-tests" not in sys.argv:
        errors = run_tests()
    if errors:
        raise SystemExit("Not packed:\n" + "\n".join(errors))
    pack()


if __name__ == "__main__":
    main()
