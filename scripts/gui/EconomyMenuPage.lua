-- The page with all settings in the general settings of the game.

EconomyMenuPage = {}
local EconomyMenuPage_mt = Class(EconomyMenuPage, FrameElement)

local NAME = "FarmEconomySettings"
local TITLE = "ao_tabTitle"
local FILENAME = Utils.getFilename("gui/EconomyMenuPage.xml", g_currentModDirectory)

--- Children of a row in the XML file.
local OPTION, LABEL, TOOLTIP = 1, 2, 1

local instance = nil

function EconomyMenuPage.new()
    local self = FrameElement.new(nil, EconomyMenuPage_mt)
    self.rows = {}
    self.productionRows = {}
    self.statusHeaders = {}
    return self
end

--- Adds the page once the menu of the game is there.
function EconomyMenuPage.install()
    if instance == nil then
        instance = EconomyMenuPage.new()
        g_gui:loadGui(FILENAME, NAME, instance)
        instance:addRows()
        EconomyMenuTab.add(instance)
    end
end

--- Settings have changed, also from another computer.
function EconomyMenuPage.onSettingsChanged()
    if instance ~= nil then
        instance:updateValues()
    end
end

function EconomyMenuPage.start()
    EconomySettings.addListener(EconomyMenuPage.onSettingsChanged)
    g_messageCenter:subscribeOneshot(MessageType.OWN_PLAYER_ENTERED, EconomyMenuPage.install, EconomyMenuPage)
end

function EconomyMenuPage.stop()
    g_messageCenter:unsubscribeAll(EconomyMenuPage)
    if instance ~= nil then
        instance.sectionTemplate:delete()
        instance.rowTemplate:delete()
        instance = nil
    end
end

function EconomyMenuPage.getTitle()
    if FarmAccess.isLocalAdmin() then
        return Formatter.text(TITLE)
    end
    return string.format("%s (%s)", Formatter.text(TITLE), Formatter.text("ao_ui_nurAdmin"))
end

local function refreshFocusIds(element)
    element.focusId = FocusManager:serveAutoFocusId()
    for _, child in ipairs(element.elements) do
        refreshFocusIds(child)
    end
end

function EconomyMenuPage:addSection(section)
    local header = self.sectionTemplate:clone(self.economyLayout)
    header.name = "sectionHeader"
    header:setVisible(true)
    header:setText(Formatter.text(section.title))
    header.focusId = FocusManager:serveAutoFocusId()
    if section.hasStatus then
        table.insert(self.statusHeaders, header)
    end
end

--- Adds a row, onChange receives the chosen value.
function EconomyMenuPage:addRow(label, tooltip, values, texts, onChange)
    local row = self.rowTemplate:clone(self.economyLayout)
    refreshFocusIds(row)
    row:setVisible(true)
    row.choices = values
    row.elements[LABEL]:setText(label)
    local option = row.elements[OPTION]
    option.elements[TOOLTIP]:setText(tooltip)
    option.target = self
    option.focusOnHighlight = true
    option:setTexts(texts)
    option.onClickCallback = function(_, state)
        if FarmAccess.isLocalAdmin() then
            onChange(values[state])
        end
    end
    return row
end

function EconomyMenuPage:addSettingRow(entry)
    local group, key, textKey = entry[1], entry[2], entry[3]
    local values, texts = SettingRows.getChoices(entry)
    local row = self:addRow(Formatter.text(textKey), Formatter.text(textKey .. "_t"), values, texts, function(value)
        EconomySettings.change({ { group, key, value } })
    end)
    row.definition = SettingDefinitions.get(group, key)
    table.insert(self.rows, row)
end

function EconomyMenuPage:addProductionRow()
    local values, texts = SettingRows.getSpeedChoices()
    local row
    row = self:addRow("", Formatter.text("ao_ui_prodEinzel_t"), values, texts, function(value)
        ProductionSpeed.setSingle(row.productionPoint, value)
    end)
    table.insert(self.productionRows, row)
    EconomyMenuTab.registerFocus({ row })
    return row
end

function EconomyMenuPage:addRows()
    for _, section in ipairs(SettingRows.SECTIONS) do
        self:addSection(section)
        for _, entry in ipairs(section.rows) do
            self:addSettingRow(entry)
        end
    end
    self.sectionTemplate:unlinkElement()
    self.rowTemplate:unlinkElement()
end

--- The productions are the last section, so their rows can be added whenever a farm builds one.
function EconomyMenuPage:updateProductions()
    local farmId = FarmAccess.getLocalFarmId()
    local productionPoints = farmId ~= nil and ProductionSpeed.getProductionPoints(farmId) or {}
    for i, productionPoint in ipairs(productionPoints) do
        local row = self.productionRows[i] or self:addProductionRow()
        row:setVisible(true)
        row.productionPoint = productionPoint
        row.elements[LABEL]:setText(ProductionSpeed.getName(productionPoint))
        row.elements[OPTION]:setState(SettingRows.findIndex(row.choices, ProductionSpeed.getSingle(productionPoint)))
        row.elements[OPTION]:setDisabled(not FarmAccess.isLocalAdmin())
    end
    for i = #productionPoints + 1, #self.productionRows do
        self.productionRows[i]:setVisible(false)
    end
end

function EconomyMenuPage:updateValues()
    local isLocked = not FarmAccess.isLocalAdmin()
    for _, header in ipairs(self.statusHeaders) do
        header:setText(PriceAutomation.getHeaderText())
    end
    for _, row in ipairs(self.rows) do
        row.elements[OPTION]:setState(SettingRows.findIndex(row.choices, EconomySettings.getValue(row.definition)))
        row.elements[OPTION]:setDisabled(isLocked)
    end
end

function EconomyMenuPage:updateAlternatingRows()
    local isEven = true
    for _, row in ipairs(self.economyLayout.elements) do
        if row.name == "sectionHeader" then
            isEven = true
        elseif row:getIsVisibleNonRec() and row.choices ~= nil then
            row:setImageColor(nil, unpack(InGameMenuSettingsFrame.COLOR_ALTERNATING[isEven]))
            isEven = not isEven
        end
    end
    self.economyLayout:invalidateLayout()
end

--- Shows the current values, called whenever the page comes into view.
function EconomyMenuPage:refresh()
    self:updateProductions()
    self:updateValues()
    self:updateAlternatingRows()
end

function EconomyMenuPage.onClickEconomyTab()
    EconomyMenuTab.select()
end
