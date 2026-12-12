-- Puts the settings page into the general settings of the game as a tab of its own.

EconomyMenuTab = {}

local TITLE = "ao_tabTitle"

local page = nil
local frame = nil

local function moveElement(element, parent, position)
    element.parent:removeElement(element)
    table.insert(parent.elements, position, element)
    element.parent = parent
end

local function isSelected()
    local paging = frame.subCategoryPaging
    return tonumber(paging.texts[paging.state]) == InGameMenuSettingsFrame.SUB_CATEGORY.FARM_ECONOMY
end

local function showPage()
    page:refresh()
    frame.settingsSlider:setDataElement(page.economyLayout)
end

--- The frame loads its focus from its own elements, the new ones have to be known as well.
function EconomyMenuTab.registerFocus(elements)
    local currentGui = FocusManager.currentGui
    FocusManager:setGui(frame.name)
    for _, element in ipairs(elements) do
        element:setTarget(frame, element.target)
        FocusManager:removeElement(element)
        FocusManager:loadElementFromCustomValues(element)
    end
    FocusManager:setGui(currentGui)
end

--- The frame looks for its titles in the texts of the game. The entry borrows one of them and
--- the hook of the update shows the real title.
local function addHeader(position)
    table.insert(InGameMenuSettingsFrame.HEADER_SLICES, position, InGameMenuSettingsFrame.HEADER_SLICES[1])
    table.insert(InGameMenuSettingsFrame.HEADER_TITLES, position, InGameMenuSettingsFrame.HEADER_TITLES[1])
    InGameMenuSettingsFrame.SUB_CATEGORY.FARM_ECONOMY = position
end

local function addTab(position)
    local tab = page.economyTab
    moveElement(page.economyPage, frame.subCategoryPages[1].parent, position)
    moveElement(tab, frame.subCategoryBox, position)
    table.insert(frame.subCategoryPages, position, page.economyPage)
    table.insert(frame.subCategoryTabs, position, tab)
    tab:setText(Formatter.text(TITLE))
    tab:updateSize()
    tab:getDescendantByName("background"):setSize(tab.size[1], tab.size[2])
    frame.subCategoryBox:invalidateLayout()
end

local function addHooks()
    frame.onFrameOpen = Utils.appendedFunction(frame.onFrameOpen, function()
        page:refresh()
        if isSelected() then
            showPage()
        end
    end)
    frame.update = Utils.appendedFunction(frame.update, function()
        if isSelected() then
            frame.categoryHeaderText:setText(EconomyMenuPage.getTitle())
        end
    end)
    local paging = frame.subCategoryPaging
    paging.onClickCallback = Utils.appendedFunction(paging.onClickCallback, function()
        if isSelected() then
            showPage()
        end
    end)
end

function EconomyMenuTab.add(menuPage)
    page, frame = menuPage, g_inGameMenu.pageSettings
    local position = #frame.subCategoryPages + 1
    addHeader(position)
    addTab(position)
    frame:updateAbsolutePosition()
    EconomyMenuTab.registerFocus({ page.economyPage, page.economyTab })
    addHooks()
end

--- Shows the page after a click on its tab.
function EconomyMenuTab.select()
    local paging = frame.subCategoryPaging
    for state, text in ipairs(paging.texts) do
        if tonumber(text) == InGameMenuSettingsFrame.SUB_CATEGORY.FARM_ECONOMY then
            paging:setState(state, true)
        end
    end
end
