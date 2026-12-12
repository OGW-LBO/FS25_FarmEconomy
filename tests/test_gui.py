"""Opens every page of the tablet, the panel of the helpers and the settings page."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from harness import new_game, run_tests

DATA = """
EconomySettings.helper.randomAvailability = false
for i = 1, 14 do addVehicle(10 + i, 1, { name = "Machine " .. i, isTool = i % 3 == 0, damage = i / 20, propertyState = i == 5 and VehiclePropertyState.LEASED or nil }) end
for i, v in ipairs(vehicles) do v.operatingTime = v.operatingTime + i * 3600000 MachineAccounts.bookCost(v, "repair", i * 100) end
for m = 1, 14 do
    for _ = 1, 20 do g_currentMission:addMoney(1000 + m, 1, MoneyType.HARVEST_INCOME, true) end
    g_currentMission:addMoney(-400, 1, MoneyType.VEHICLE_REPAIR, true)
    nextMonth()
end
openDialog = nil
"""
CHECK_TEXTS = """
local function check(element)
    if element.text ~= nil and (string.find(element.text, "Missing") or string.find(element.text, "%%[sd]")
            or string.find(element.text, "nan") or string.find(element.text, "inf$")) then
        error("bad text in " .. tostring(element.id) .. ": " .. element.text)
    end
    if element.size[1] < 0 or element.size[2] < 0 then error("negative size of " .. tostring(element.id)) end
    for _, child in ipairs(element.elements) do check(child) end
end
"""


TABLET = DATA + CHECK_TEXTS + """
FarmTablet.open()
local tablet = openDialog
if tablet == nil then return "not open" end
"""

TESTS = [
    ("all pages of the tablet fill without errors", TABLET + """
        for page = 0, 4 do
            tablet:setPage(page)
            tablet:update(20000)
            check(tablet)
            if not tablet["page" .. page].visible then return "page " .. page .. " is hidden" end
            if tablet["page" .. (page + 1) % 5].visible then return "two pages" end
        end
        return true"""),
    ("views, months and scrolling of the cash book", TABLET + """
        tablet:setPage(FarmTablet.CASH_BOOK)
        for view = 1, #tablet.bookViewOption.texts do
            tablet:onClickBookView(view)
            for period = 1, #tablet.bookPeriodOption.texts do tablet:onClickBookPeriod(period) tablet:update(20) check(tablet) end
        end
        tablet:onClickBookView(1) tablet:onClickBookPeriod(2) tablet:update(20)
        local first = tablet.rowText1.text .. tablet.rowTime1.text
        for _ = 1, 30 do tablet:onClickScrollDown() end
        check(tablet)
        local start = tablet.book.start
        for _ = 1, 30 do tablet:onClickScrollUp() end
        return start > 0 and start < 30 and tablet.book.start == 0"""),
    ("sorting, filters and details of the machines", TABLET + """
        tablet:setPage(FarmTablet.FLEET)
        for period = 1, 3 do
            tablet:onClickFleetPeriod(period) tablet:update(20)
            for sort = 1, 5 do tablet:onClickFleetSort(sort) tablet:update(20) check(tablet) end
        end
        for filter = 1, 5 do tablet:onClickFleetFilter(filter) tablet:update(20) check(tablet) end
        tablet:onClickFleetFilter(1) tablet:update(20)
        for _ = 1, 9 do tablet:scroll(2) end
        if tablet.fleet.start ~= 4 then return "start " .. tablet.fleet.start end
        for i = 1, 10 do tablet:onClickMachine(tablet["machineRow" .. i]) tablet:update(20) check(tablet) end
        return tablet.detailName.text ~= "" and tablet.detailName.text ~= nil"""),
    ("the admin goes through the farms, a player stays on the own one", TABLET + """
        if tablet.farmId ~= 1 then return "wrong farm" end
        tablet:onClickFarm()
        if tablet.farmId ~= 2 then return "farm 2 is missing" end
        for page = 0, 4 do tablet:setPage(page) tablet:update(20000) check(tablet) end
        tablet:onClickFarm()
        return tablet.farmId == 1"""),
    ("an empty farm and a spectator open the tablet", CHECK_TEXTS + """
        for _, farmId in ipairs({ 2, 0 }) do
            localFarmId = farmId
            FarmTablet.open()
            for page = 0, 4 do openDialog:setPage(page) openDialog:update(20000) check(openDialog) end
            openDialog:onClickBack()
        end
        return openDialog == nil"""),
    ("a client opens the tablet before the numbers arrive", CHECK_TEXTS + """
        FarmTablet.open()
        for page = 0, 4 do openDialog:setPage(page) openDialog:update(20000) check(openDialog) end
        return #toServer.sent > 4"""  , "client"),
    ("the tablet shows the tasks of Farm Overview", TABLET + """
        FS25_FarmOverview = { TaskAnalyzer = { COL = { urgent = { 1, 0.3, 0.2 } }, KATEGORIEN = setmetatable({}, { __index = function() return { col = { 1, 1, 1 } } end }),
            tasks = {}, statusOf = function() return 0 end, build = function() end } }
        for _, cat in ipairs({ "field", "animal", "production", "storage" }) do
            table.insert(FS25_FarmOverview.TaskAnalyzer.tasks, { cat = cat, prio = 1, text = "Task " .. cat, detail = "detail", value = "1" })
        end
        tablet:setPage(0) tablet:update(20000) check(tablet)
        local color = tablet.taskText1.textColor
        return tablet.taskText1.text == "Task field" and tablet.taskText3.text == "Task production" and tablet.taskText4.text == ""
            and color[2] == 0.3 and color[4] == 1 and tablet.taskMark1.imageColor[4] == 1"""),
    ("the panel of the helpers changes the settings", CHECK_TEXTS + """
        commands.hlMenu()
        local dialog = openDialog
        check(dialog)
        dialog:onClickChoice(2, dialog.modeOption)
        dialog:onClickPrice(21, dialog.harvestOption)
        dialog:onClickSwitch(1, dialog.freeOption)
        local settings = EconomySettings.helper
        return settings.paymentMode == 1 and settings.priceHarvest == 1000 and settings.difficultyLevel == 4 and settings.freeSupplies == false
            and settings.priceLight == 200"""),
    ("the settings page is a tab of the game", CHECK_TEXTS + """
        local position = InGameMenuSettingsFrame.SUB_CATEGORY.FARM_ECONOMY
        if position ~= 3 or #settingsFrame.subCategoryPages ~= 3 or #settingsFrame.subCategoryTabs ~= 3 then return "no tab" end
        settingsFrame.subCategoryPaging.state = 3
        settingsFrame.onFrameOpen(settingsFrame)
        settingsFrame.update(settingsFrame, 16)
        local page = settingsFrame.subCategoryPages[3]
        check(page)
        return FocusManager.numLoaded > 0 and FocusManager.currentGui == "Menu" and not string.find(settingsFrame.categoryHeaderText.text, "ui_")"""),
    ("every option of the settings page can be chosen", """
        settingsFrame.subCategoryPaging.state = 3
        settingsFrame.onFrameOpen(settingsFrame)
        local count = 0
        local function visit(element)
            if element.choices ~= nil then
                local option = element.elements[1]
                for state = 1, #option.texts do option.onClickCallback(option.target, state) end
                count = count + 1
            end
            for _, child in ipairs(element.elements) do visit(child) end
        end
        visit(settingsFrame.subCategoryPages[3])
        return count > 35 and #warnings == 0 or count"""),
    ("the page lists more than thirty productions", """
        for i = 1, 45 do
            g_currentMission.productionChainManager:addProductionPoint({ ownerFarmId = 1, productions = { { cyclesPerMonth = 10 } }, getName = function() return "P" .. i end,
                owningPlaceable = { getUniqueId = function() return "p" .. i end, getName = function() return "P" .. i end } })
        end
        settingsFrame.onFrameOpen(settingsFrame)
        local count = 0
        local function visit(element)
            if element.productionPoint ~= nil and element.visible then count = count + 1 end
            for _, child in ipairs(element.elements) do visit(child) end
        end
        visit(settingsFrame.subCategoryPages[3])
        return count == 46 or count"""),
]

if __name__ == "__main__":
    sys.exit(run_tests(TESTS))
