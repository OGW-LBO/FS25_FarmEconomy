-- The home page of the farm computer: the most important numbers and the tasks of the farm
-- from the mod Farm Overview.

TabletHome = {}

local OVERVIEW_MOD = "FS25_FarmOverview"
local NUM_ROWS = 8
local MAX_PRIORITY = 2
local TASK_CATEGORIES = { field = true, animal = true, production = true }
local STATUS_TAKEN = "taken"

local COLOR = TabletView.COLOR
local text, money, format = Formatter.text, Formatter.money, Formatter.format

local function getTaskAnalyzer()
    local environment = ModEnvironment.get(OVERVIEW_MOD)
    return environment ~= nil and environment.TaskAnalyzer or nil
end

--- Returns the open tasks, the urgent ones first.
local function getTasks(analyzer)
    analyzer.build()
    local tasks = {}
    for priority = 1, MAX_PRIORITY do
        for _, task in ipairs(analyzer.tasks) do
            if task.prio == priority and TASK_CATEGORIES[task.cat] and analyzer.statusOf(task) ~= STATUS_TAKEN then
                table.insert(tasks, task)
            end
        end
    end
    return tasks
end

local function fillTile(tablet, index, label, value, color, sub)
    TabletView.setText(tablet["homeLabel" .. index], text(label), COLOR.grey)
    TabletView.setText(tablet["homeValue" .. index], value, color)
    TabletView.setText(tablet["homeSub" .. index], sub, COLOR.grey)
end

local function fillTiles(tablet)
    local farmId = tablet.farmId
    local balance = FarmAccess.getBalance(farmId)
    fillTile(tablet, 1, "ao_pc_stKonto", money(balance), balance >= 0 and COLOR.white or COLOR.bad,
        format("ao_pc_stKredit", money(FarmAccess.getLoan(farmId))))

    local packet = CashBook.packets[farmId]
    if packet ~= nil then
        local sums = TabletView.getSums(packet, GameClock.getYear(), GameClock.getPeriod())
        local result = sums.income - sums.expense
        fillTile(tablet, 2, "ao_pc_stMonat", money(result), result >= 0 and COLOR.good or COLOR.bad,
            format("ao_pc_stEinAus", money(sums.income), money(sums.expense)))
    else
        fillTile(tablet, 2, "ao_pc_stMonat", "-", COLOR.white, text("ao_pc_laedt"))
    end

    local charges = ChargesOverview.packets[farmId]
    local nextMonth = text("ao_pc_stWechsel") .. ": " .. TabletView.getNextMonthText()
    if charges ~= nil then
        local due = TabletView.getDueCharges(charges)
        fillTile(tablet, 3, "ao_pc_stAbgaben", money(due), due > 0 and COLOR.expense or COLOR.white, nextMonth)
        fillTile(tablet, 4, "ao_pc_stHelfer", Formatter.number(charges.helperWorking),
            charges.helperWorking > 0 and COLOR.accent or COLOR.white, text("ao_pc_hlMonat") .. ": " .. money(charges.helperMonth))
    else
        fillTile(tablet, 3, "ao_pc_stAbgaben", "-", COLOR.white, nextMonth)
        fillTile(tablet, 4, "ao_pc_stHelfer", "-", COLOR.white, "")
    end
end

local function fillTask(tablet, index, task, analyzer)
    tablet["taskMark" .. index]:setVisible(task ~= nil)
    if task == nil then
        for _, prefix in ipairs({ "taskText", "taskDetail", "taskValue" }) do
            tablet[prefix .. index]:setText("")
        end
        return
    end
    local category = analyzer.KATEGORIEN[task.cat]
    TabletView.setColor(tablet["taskMark" .. index], category ~= nil and category.col or COLOR.white)
    TabletView.setText(tablet["taskText" .. index], task.text or "", task.prio == 1 and analyzer.COL.urgent or COLOR.white)
    TabletView.setText(tablet["taskDetail" .. index], task.detail or "", COLOR.grey)
    TabletView.setText(tablet["taskValue" .. index], task.value or "", COLOR.white)
end

function TabletHome.request(tablet)
    CashBook.request(tablet.farmId, 0)
    ChargesOverview.request(tablet.farmId)
end

function TabletHome.fill(tablet)
    fillTiles(tablet)
    TabletView.setText(tablet.taskTitle, text("ao_pc_tabAufgaben"), COLOR.white)

    local analyzer = getTaskAnalyzer()
    local tasks = analyzer ~= nil and getTasks(analyzer) or {}
    local hint = ""
    if analyzer == nil then
        hint = text("ao_pc_foFehlt")
    elseif #tasks == 0 then
        hint = text("ao_pc_tabRuhig")
    end
    TabletView.setText(tablet.taskEmpty, hint, COLOR.grey)
    for i = 1, NUM_ROWS do
        fillTask(tablet, i, tasks[i], analyzer)
    end
    TabletView.setText(tablet.taskFooter, #tasks > NUM_ROWS and format("ao_pc_tabMehr", #tasks - NUM_ROWS) or "", COLOR.grey)
end

FarmTablet.registerPage(FarmTablet.HOME, TabletHome)
