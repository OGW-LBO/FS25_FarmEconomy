-- The farm computer: a tablet with pages for the finances, the machines and the charges of a
-- farm. The pages add themselves with FarmTablet.registerPage.

FarmTablet = {}
local FarmTablet_mt = Class(FarmTablet, MessageDialog)

FarmTablet.NAME = "FarmEconomyTablet"

FarmTablet.HOME = 0
FarmTablet.OVERVIEW = 1
FarmTablet.CASH_BOOK = 2
FarmTablet.FLEET = 3
FarmTablet.CHARGES = 4
FarmTablet.NUM_PAGES = 4

local CLOCK_INTERVAL_MS = 1000
local DATA_INTERVAL_MS = 10000
local ROWS_PER_SCROLL = 2

local modDirectory = g_currentModDirectory

local APP_IMAGES = { "images/appOverview.dds", "images/appCashBook.dds", "images/appFleet.dds", "images/appCharges.dds" }

--- The pages by number. fill(tablet) shows the data, request(tablet) asks the server for it,
--- prepare(tablet) and scroll(tablet, numRows) are optional.
local pages = {}

local openTablet = nil
local lastPage = FarmTablet.HOME

function FarmTablet.registerPage(number, page)
    pages[number] = page
end

function FarmTablet.new(target, customMt)
    local self = MessageDialog.new(target, customMt or FarmTablet_mt)
    self.page = FarmTablet.HOME
    self.farmId = nil
    self.clockTimer, self.dataTimer = 0, 0
    self.isDirty = false
    self.book = { view = 1, periodKey = nil, start = 0 }
    self.fleet = { period = MachineReport.YEAR, sort = 1, filter = 1, start = 0, selected = nil, visible = {} }
    return self
end

--- Loads the tablet once at the start of the mission.
function FarmTablet.load()
    g_gui:loadGui(Utils.getFilename("gui/FarmTablet.xml", modDirectory), FarmTablet.NAME, FarmTablet.new())
end

function FarmTablet.open()
    if not g_gui:getIsGuiVisible() then
        g_gui:showDialog(FarmTablet.NAME)
    end
end

local function getImage(filename)
    return Utils.getFilename(filename, modDirectory)
end

--- The colored areas all use one white image.
local function setAreaImages(element)
    if element.profile == "farmTabletArea" then
        element:setImageFilename(getImage("images/white.dds"))
    end
    for _, child in ipairs(element.elements) do
        setAreaImages(child)
    end
end

function FarmTablet:setImages()
    setAreaImages(self.dialogElement)
    self.screenImage:setImageFilename(getImage("images/hofpc.dds"))
    for i, filename in ipairs(APP_IMAGES) do
        self["appIcon" .. i]:setImageFilename(getImage(filename))
    end
    for _, prefix in ipairs({ "bookScroll", "fleetScroll" }) do
        self[prefix .. "Up"]:setImageFilename(getImage("images/arrowUp.dds"))
        self[prefix .. "Down"]:setImageFilename(getImage("images/arrowDown.dds"))
    end
    self.hasImages = true
end

function FarmTablet:onOpen()
    FarmTablet:superClass().onOpen(self)
    openTablet = self
    if not self.hasImages then
        self:setImages()
    end
    self.farmId = FarmAccess.getLocalFarmId()
    for _, page in pairs(pages) do
        if page.prepare ~= nil then
            page.prepare(self)
        end
    end
    self:setPage(lastPage)
end

function FarmTablet:onClose()
    lastPage = self.page
    openTablet = nil
    FarmTablet:superClass().onClose(self)
end

function FarmTablet:onClickBack()
    self:close()
    return false
end

--- Admins may look at the numbers of every farm.
function FarmTablet:canChooseFarm()
    return FarmAccess.isLocalAdmin() and #FarmAccess.getPlayerFarmIds() > 1
end

function FarmTablet:onClickFarm()
    local farmIds = FarmAccess.getPlayerFarmIds()
    local nextFarmId = farmIds[1]
    for i, farmId in ipairs(farmIds) do
        if farmId == self.farmId and farmIds[i + 1] ~= nil then
            nextFarmId = farmIds[i + 1]
        end
    end
    self.farmId = nextFarmId
    self.book.periodKey, self.book.start = nil, 0
    self.fleet.selected, self.fleet.start = nil, 0
    self:setPage(self.page)
end

function FarmTablet:setPage(number)
    self.page = number
    for i = FarmTablet.HOME, FarmTablet.NUM_PAGES do
        self["page" .. i]:setVisible(i == number)
    end
    self.homeButton:setVisible(number ~= FarmTablet.HOME)
    self.titleText:setText(Formatter.text(number == FarmTablet.HOME and "ao_pc_titel" or "ao_pc_tab" .. number))
    self:requestData()
    self:fill()
end

function FarmTablet:requestData()
    self.dataTimer = 0
    if self.farmId ~= nil then
        pages[self.page].request(self)
    end
end

function FarmTablet:fill()
    self.isDirty = false
    TabletStatus.fill(self)
    if self.farmId ~= nil then
        pages[self.page].fill(self)
    end
end

--- New numbers for a farm have arrived, several at once only refresh the page once.
function FarmTablet.onDataReceived(farmId)
    if openTablet ~= nil and openTablet.farmId == farmId then
        openTablet.isDirty = true
    end
end

function FarmTablet:update(dt)
    FarmTablet:superClass().update(self, dt)
    self.dataTimer = self.dataTimer + dt
    if self.dataTimer >= DATA_INTERVAL_MS then
        self:requestData()
        self.isDirty = true
    end
    self.clockTimer = self.clockTimer + dt
    if self.clockTimer >= CLOCK_INTERVAL_MS then
        self.clockTimer = 0
        TabletStatus.fill(self)
    end
    if self.isDirty then
        self:fill()
    end
end

function FarmTablet:scroll(numRows)
    local page = pages[self.page]
    if page.scroll ~= nil and self.farmId ~= nil then
        page.scroll(self, numRows)
        page.fill(self)
    end
end

function FarmTablet:mouseEvent(posX, posY, isDown, isUp, button, eventUsed)
    eventUsed = FarmTablet:superClass().mouseEvent(self, posX, posY, isDown, isUp, button, eventUsed)
    if isDown and not eventUsed then
        if Input.isMouseButtonPressed(Input.MOUSE_BUTTON_WHEEL_UP) then
            self:scroll(-ROWS_PER_SCROLL)
            return true
        elseif Input.isMouseButtonPressed(Input.MOUSE_BUTTON_WHEEL_DOWN) then
            self:scroll(ROWS_PER_SCROLL)
            return true
        end
    end
    return eventUsed
end

function FarmTablet:onClickScrollUp()
    self:scroll(-ROWS_PER_SCROLL)
end

function FarmTablet:onClickScrollDown()
    self:scroll(ROWS_PER_SCROLL)
end

function FarmTablet:onClickApp(element)
    for i = 1, FarmTablet.NUM_PAGES do
        if self["appButton" .. i] == element then
            self:setPage(i)
        end
    end
end

function FarmTablet:onClickHome()
    self:setPage(FarmTablet.HOME)
end
