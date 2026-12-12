-- The panel for the wages of the helpers, opened with a key.

HelperDialog = {}
local HelperDialog_mt = Class(HelperDialog, MessageDialog)

HelperDialog.NAME = "FarmEconomyHelperDialog"

local FILENAME = Utils.getFilename("gui/HelperDialog.xml", g_currentModDirectory)
local MAX_PRICE = 3000
local PRICE_STEP = 50

--- Options with a list of texts, the value is the index of the text minus one.
local CHOICES = {
    modeOption = { key = "paymentMode", texts = { "hl_mStunde", "hl_mFest" } },
    difficultyOption = { key = "difficultyLevel", texts = { "hl_diffAuto", "hl_diffLeicht", "hl_diffNormal", "hl_diffSchwer", "hl_diffEigen" } },
    levelOption = { key = "wageLevel", texts = { "hl_optAzubi", "hl_optQuer", "hl_optAusgelernt", "hl_optEigen" } },
}

local PRICES = {
    fixedWageOption = "fixedWage",
    lightOption = "priceLight",
    mediumOption = "priceMedium",
    groundOption = "priceGround",
    baleOption = "priceBale",
    harvestOption = "priceHarvest",
    chopOption = "priceChop",
}

local SWITCHES = {
    enabledOption = "isActive",
    randomOption = "randomAvailability",
    freeOption = "freeSupplies",
    successOption = "onlyOnSuccess",
}

function HelperDialog.new(target, customMt)
    return MessageDialog.new(target, customMt or HelperDialog_mt)
end

--- Loads the dialog once at the start of the mission.
function HelperDialog.load()
    g_gui:loadGui(FILENAME, HelperDialog.NAME, HelperDialog.new())
end

function HelperDialog.open()
    if not g_gui:getIsGuiVisible() then
        g_gui:showDialog(HelperDialog.NAME)
    end
end

local function getTexts(keys)
    local texts = {}
    for i, key in ipairs(keys) do
        texts[i] = Formatter.text(key)
    end
    return texts
end

function HelperDialog:onOpen()
    HelperDialog:superClass().onOpen(self)
    for id, choice in pairs(CHOICES) do
        self[id]:setTexts(getTexts(choice.texts))
    end
    local priceTexts = {}
    for price = 0, MAX_PRICE, PRICE_STEP do
        table.insert(priceTexts, Formatter.money(price))
    end
    for id in pairs(PRICES) do
        self[id]:setTexts(priceTexts)
    end
    self:updateAlternatingRows()
    self:updateValues()
end

function HelperDialog:updateValues()
    local isLocked = not FarmAccess.isLocalAdmin()
    for id, choice in pairs(CHOICES) do
        self[id]:setState(EconomySettings.helper[choice.key] + 1)
        self[id]:setDisabled(isLocked)
    end
    for id, key in pairs(PRICES) do
        local index = Formatter.round(HelperMarket.getPrice(key) / PRICE_STEP) + 1
        self[id]:setState(math.min(index, MAX_PRICE / PRICE_STEP + 1))
        self[id]:setDisabled(isLocked)
    end
    for id, key in pairs(SWITCHES) do
        self[id]:setIsChecked(EconomySettings.helper[key], true)
        self[id]:setDisabled(isLocked)
    end
    self.adminHint:setVisible(isLocked)
end

function HelperDialog:updateAlternatingRows()
    local isEven = true
    for _, row in ipairs(self.settingsLayout.elements) do
        if row.name == "sectionHeader" then
            isEven = true
        else
            row:setImageColor(nil, unpack(InGameMenuSettingsFrame.COLOR_ALTERNATING[isEven]))
            isEven = not isEven
        end
    end
    self.settingsLayout:invalidateLayout()
end

function HelperDialog:onClickChoice(state, element)
    local choice = CHOICES[element.id]
    EconomySettings.change({ { "helper", choice.key, state - 1 } })
    self:updateValues()
end

--- A price of the player switches to the custom difficulty and keeps the other prices.
function HelperDialog:onClickPrice(state, element)
    local changes = {}
    for key in pairs(HelperMarket.BASE_PRICES) do
        table.insert(changes, { "helper", key, HelperMarket.getPrice(key) })
    end
    table.insert(changes, { "helper", PRICES[element.id], (state - 1) * PRICE_STEP })
    table.insert(changes, { "helper", "difficultyLevel", HelperMarket.DIFFICULTY_CUSTOM })
    EconomySettings.change(changes)
    self:updateValues()
end

function HelperDialog:onClickSwitch(state, element)
    EconomySettings.change({ { "helper", SWITCHES[element.id], state == CheckedOptionElement.STATE_CHECKED } })
end

function HelperDialog:onClickBack()
    self:close()
    return false
end
