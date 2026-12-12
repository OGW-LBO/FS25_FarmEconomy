-- Stand-in for the GUI of the game. The elements come from the XML files of the mod and know
-- only the functions the game really has.

local function noop() end
GuiElement = {}
GuiElement.__index = GuiElement
for _, name in ipairs({ "updateAbsolutePosition", "updateSize", "invalidateLayout", "setDataElement", "onOpen", "onClose", "update",
    "setTextSize", "applyProfile", "setTextBold", "delete" }) do
    GuiElement[name] = noop
end
local function copy(list) return { unpack(list) } end
function newElement(d)
    local element = setmetatable(d or {}, GuiElement)
    element.elements, element.texts, element.visible, element.state = element.elements or {}, element.texts or {}, true, 1
    element.position, element.size = element.position or { 0.1, 0.1 }, element.size or { 0.2, 0.2 }
    return element
end
function GuiElement:setText(text) assert(type(text) == "string", "no text for " .. tostring(self.id)) self.text = text end
function GuiElement:setTextColor(r, g, b, a) assert(a ~= nil) self.textColor = { r, g, b, a } end
function GuiElement:setImageColor(state, r, g, b, a) assert(a ~= nil) self.imageColor = { r, g, b, a } end
function GuiElement:setImageFilename(name) self.image = name end
function GuiElement:setVisible(value) assert(type(value) == "boolean", "no boolean") self.visible = value end
function GuiElement:getIsVisible() return self.visible end
function GuiElement:getIsVisibleNonRec() return self.visible end
function GuiElement:setDisabled(value) assert(type(value) == "boolean", "no boolean") self.disabled = value end
function GuiElement:setSize(x, y) assert(x == x and (y == nil or y == y)) self.size = { x or self.size[1], y or self.size[2] } end
function GuiElement:setPosition(x, y) self.position = { x or self.position[1], y or self.position[2] } end
function GuiElement:setTexts(texts)
    for _, text in ipairs(texts) do assert(type(text) == "string" and not string.find(text, "Missing"), "bad option " .. tostring(text)) end
    self.texts = texts
end
function GuiElement:setState(state, force)
    assert(#self.texts == 0 or self.texts[state] ~= nil, "state without text: " .. tostring(state))
    self.state = state
    if force and self.onClickCallback ~= nil then self.onClickCallback(self.target, state) end
end
function GuiElement:getState() return self.state end
function GuiElement:setIsChecked(value) self.isChecked = value end
function GuiElement:getIsChecked() return self.isChecked == true end
function GuiElement:setTarget(target, original)
    if self.target == original then self.target = target end
    for _, child in ipairs(self.elements) do child:setTarget(target, original) end
end
function GuiElement:addElement(child) table.insert(self.elements, child) child.parent = self end
function GuiElement:removeElement(child)
    for i, other in ipairs(self.elements) do if other == child then table.remove(self.elements, i) child.parent = nil return end end
end
function GuiElement:unlinkElement() if self.parent ~= nil then self.parent:removeElement(self) end end
function GuiElement:clone(parent)
    local clone = newElement({ name = self.name, profile = self.profile, position = copy(self.position), size = copy(self.size),
        target = self.target, onClickCallback = self.onClickCallback })
    clone.visible = self.visible
    if parent ~= nil then parent:addElement(clone) end
    for _, child in ipairs(self.elements) do child:clone(clone) end
    return clone
end
function GuiElement:getDescendantByName(name)
    for _, child in ipairs(self.elements) do
        local found = child.name == name and child or child:getDescendantByName(name)
        if found ~= nil then return found end
    end
end
FrameElement = setmetatable({ new = function(_, mt) return setmetatable(newElement(), mt) end }, GuiElement)
MessageDialog = setmetatable({ new = function(_, mt) return setmetatable(newElement(), mt) end,
    mouseEvent = function(_, _, _, _, _, _, eventUsed) return eventUsed end,
    close = function(self) self:onClose() openDialog = nil end }, GuiElement)
CheckedOptionElement = { STATE_CHECKED = 2, STATE_UNCHECKED = 1 }
InfoDialog = { show = function(text) shownInfo = text end }
HUD = { COLOR = { ACTIVE = { 1, 1, 1, 1 } } }
InGameMenuSettingsFrame = { COLOR_ALTERNATING = { [true] = { 0, 0, 0, 1 }, [false] = { 0, 0, 0, 0.5 } }, SUB_CATEGORY = { GAME = 1, GENERAL = 2 },
    HEADER_SLICES = { "gui.a", "gui.b" }, HEADER_TITLES = { "ui_a", "ui_b" } }
FocusManager = { currentGui = "Menu", numLoaded = 0, nextId = 0, removeElement = noop }
function FocusManager:serveAutoFocusId() FocusManager.nextId = FocusManager.nextId + 1 return "focus" .. FocusManager.nextId end
function FocusManager:setGui(name) self.currentGui = name end
function FocusManager:loadElementFromCustomValues(element) assert(self.currentGui == "ingameMenuSettings") self.numLoaded = self.numLoaded + 1 return true end

local pageParent, tabBox = newElement(), newElement()
settingsFrame = newElement({ name = "ingameMenuSettings", subCategoryPages = {}, subCategoryTabs = { newElement(), newElement() }, subCategoryBox = tabBox,
    subCategoryPaging = newElement({ texts = { "1", "2", "3" }, onClickCallback = noop }), categoryHeaderText = newElement(), settingsSlider = newElement() })
settingsFrame.onFrameOpen = noop
for i = 1, 2 do
    local page = newElement()
    pageParent:addElement(page)
    settingsFrame.subCategoryPages[i] = page
end
g_inGameMenu = { pageSettings = settingsFrame }

dialogs, guiTrees = {}, {}
g_gui = { getIsGuiVisible = function() return openDialog ~= nil end }
--- Builds the elements from the tree the test has read from the XML file.
function g_gui:loadGui(filename, name, controller)
    local function build(node)
        local element = newElement({ id = node.id, name = node.name, profile = node.profile, target = controller,
            position = { node.x, node.y }, size = { node.width, node.height } })
        if node.text ~= nil then element.text = node.text end
        if node.onClick ~= nil then
            element.onClickCallback = controller[node.onClick]
            assert(element.onClickCallback ~= nil, "missing callback " .. node.onClick)
        end
        if node.id ~= nil then controller[node.id] = element end
        for _, child in ipairs(node.children) do element:addElement(build(child)) end
        return element
    end
    local root = build(assert(guiTrees[filename], "unknown file " .. filename))
    root.profile = nil
    controller.name = name
    controller.dialogElement = controller.dialogElement or root
    controller:addElement(root)
    dialogs[name] = controller
end
function g_gui:showDialog(name) openDialog = assert(dialogs[name]) openDialog:onOpen() return openDialog end
