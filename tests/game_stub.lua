-- Small stand-in for the parts of the game the mod touches: two farms with land, machines and
-- a production. Everything is kept in plain tables the tests can look at and change.

g_currentModDirectory = "mod/"
g_currentModName = "FS25_FarmEconomy"
g_currentModSettingsDirectory = "settings/"
g_time = 0
GS_PRIO_VERY_LOW = 5
math.randomseed(1)
logLines, warnings = {}, {}
local function log(text, ...) table.insert(logLines, select("#", ...) > 0 and string.format(text, ...) or text) end
Logging = { info = log, error = log, warning = function(text, ...) table.insert(warnings, string.format(text, ...)) end }
local clock = 0
function getTimeSec() clock = clock + 0.0001 return clock end
function getDate(format) return (string.gsub(string.gsub(format, "%%d.*", "12.12.2026 10:00"), "%%Y.*", "2026-12-12 10:00:00")) end
function getTextWidth(size, text) return #text * size * 0.5 end
drawnTexts = {}
function renderText(_, _, _, text) table.insert(drawnTexts, text) end
function setTextAlignment() end
function setTextBold() end
function setTextColor() end
function utf8Strlen(text) return #text end
function utf8Substr(text, first, count) return string.sub(text, first + 1, first + count) end
RenderText = { ALIGN_LEFT = 0, ALIGN_RIGHT = 1, ALIGN_CENTER = 2 }
bit32 = { band = function(a, b) return (a % (2 * b) >= b) and b or 0 end }
function table.size(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
local noop = function() end

function Class(class, base)
    class = class or {}
    setmetatable(class, { __index = base })
    class.superClass = function() return base end
    class.class = function() return class end
    return { __index = class }
end
Utils = {
    appendedFunction = function(old, new) return function(...) local r = old ~= nil and old(...) or nil new(...) return r end end,
    prependedFunction = function(old, new) return function(...) new(...) return old(...) end end,
    overwrittenFunction = function(old, new) return function(self, ...) return new(self, old, ...) end end,
    getFilename = function(name, directory) return directory .. name end,
}
MathUtil = { vector2Length = function(x, y) return math.sqrt(x * x + y * y) end }
XMLValueType = { BOOL = 1, FLOAT = 2, INT = 3, STRING = 4 }

g_modIsLoaded = {}

-- files
files, textFiles, folders = {}, {}, {}
function createFolder(path) folders[path] = true end
function fileExists(path) return files[path] ~= nil or textFiles[path] ~= nil end
io = { open = function(path, mode)
    assert(mode == "w", "only writing is allowed")
    textFiles[path] = ""
    return { write = function(_, text) textFiles[path] = textFiles[path] .. text end, close = noop }
end }
local function normalized(path) return (string.gsub(path, "%(0%)", "")) end
XMLFile = {}
XMLFile.__index = XMLFile
function XMLFile.create(_, path) return setmetatable({ path = path, data = {} }, XMLFile) end
function XMLFile.loadIfExists(_, path)
    if files[path] == nil then return nil end
    local data = {}
    for key, value in pairs(files[path]) do data[key] = value end
    return setmetatable({ path = path, data = data }, XMLFile)
end
function XMLFile:save() files[self.path] = self.data end
function XMLFile:delete() end
function XMLFile:hasProperty(path)
    if self.nodes == nil then
        self.nodes = {}
        for key in pairs(self.data) do
            self.nodes[key] = true
            for position in string.gmatch(key, "()[.#]") do self.nodes[string.sub(key, 1, position - 1)] = true end
        end
    end
    return self.nodes[normalized(path)] == true
end
function XMLFile:iterate(path, callback)
    local i = 0
    while self:hasProperty(string.format("%s(%d)", path, i)) do
        callback(i + 1, string.format("%s(%d)", path, i))
        i = i + 1
    end
end
local function checked(kind, value, path)
    assert(value ~= nil, "nil written to " .. path)
    if kind == "Int" then
        assert(value % 1 == 0, "no whole number for " .. path)
    elseif kind == "Float" then
        assert(type(value) == "number" and value == value and value < math.huge, "no number for " .. path)
        value = tonumber(string.format("%.6f", value))
    else
        assert(type(value) == (kind == "Bool" and "boolean" or "string"), "wrong type for " .. path)
    end
    return value
end
for _, kind in ipairs({ "String", "Int", "Float", "Bool" }) do
    XMLFile["set" .. kind] = function(self, path, value) self.nodes, self.data[normalized(path)] = nil, checked(kind, value, path) end
    XMLFile["get" .. kind] = function(self, path, default)
        local value = self.data[normalized(path)]
        if value == nil then return default end
        return value
    end
end
function XMLFile:setValue(path, value)
    assert(value ~= nil, "nil written to " .. path)
    self.nodes, self.data[normalized(path)] = nil, value
end
XMLFile.getValue = XMLFile.getString

-- network, values stay in the list so a test can hand them to another game
stream = {}
local function write(_, value, bits)
    assert(value ~= nil, "nil written")
    table.insert(stream, value)
    return value
end
local function read() assert(#stream > 0, "stream exhausted") return table.remove(stream, 1) end
for _, name in ipairs({ "Bool", "String", "Float32", "Int32", "UInt8", "UInt16", "UIntN" }) do
    _G["streamRead" .. name] = read
end
for name, kind in pairs({ Bool = "boolean", String = "string", Float32 = "number" }) do
    _G["streamWrite" .. name] = function(_, value)
        assert(type(value) == kind, name .. " expected, got " .. type(value))
        return write(_, value)
    end
end
local function writeWhole(min, max)
    return function(_, value, bits)
        local limit = bits ~= nil and 2 ^ bits - 1 or max
        assert(value % 1 == 0 and value >= min and value <= limit, "value does not fit the stream: " .. tostring(value))
        return write(_, value)
    end
end
streamWriteUInt8 = writeWhole(0, 255)
streamWriteUInt16 = writeWhole(0, 65535)
streamWriteInt32 = writeWhole(-2 ^ 31, 2 ^ 31 - 1)
streamWriteUIntN = writeWhole(0, 0)
networkObjects = {}
local function networkObject(object, id) object.networkId = id networkObjects[id] = object return object end
NetworkUtil = {
    writeNodeObject = function(_, object) write(_, object.networkId) end,
    readNodeObject = function() return networkObjects[read()] end,
    convertToNetworkFilename = function(path) return path end,
}
Event = { new = function(mt) return setmetatable({}, mt) end }
eventClasses, eventNames = {}, {}
function InitEventClass(class, name) eventClasses[name] = class eventNames[class] = name end
--- Writes an event and returns the name of its class and the values.
function packEvent(event, connection)
    stream = {}
    event:writeStream(0, connection)
    local values = stream
    stream = {}
    return eventNames[getmetatable(event).__index], values
end
--- Reads an event that came over the connection.
function unpackEvent(name, values, connection)
    stream = values
    eventClasses[name].emptyNew():readStream(0, connection)
    assert(#stream == 0, name .. " was not read completely")
end

-- messages
MessageType = { AI_JOB_STOPPED = 1, CURRENT_MISSION_LOADED = 2, DAY_CHANGED = 3, FARM_DELETED = 4, OWN_PLAYER_ENTERED = 5, PERIOD_CHANGED = 6 }
subscriptions = {}
g_messageCenter = {}
function g_messageCenter:subscribe(message, callback, target)
    assert(message ~= nil and callback ~= nil, "subscription without message or callback")
    table.insert(subscriptions, { message = message, callback = callback, target = target })
end
function g_messageCenter:subscribeOneshot(message, callback, target)
    self:subscribe(message, callback, target)
    subscriptions[#subscriptions].isOneshot = true
end
function g_messageCenter:unsubscribeAll(target)
    for i = #subscriptions, 1, -1 do if subscriptions[i].target == target then table.remove(subscriptions, i) end end
end
function g_messageCenter:publish(message, ...)
    for _, entry in ipairs({ unpack(subscriptions) }) do
        if entry.message == message then
            if entry.isOneshot then
                for i, other in ipairs(subscriptions) do if other == entry then table.remove(subscriptions, i) break end end
            end
            entry.callback(entry.target, ...)
        end
    end
end

-- money
MoneyType = { registered = {} }
for name, statistic in pairs({ AI = "wagePayment", OTHER = "other", PROPERTY_MAINTENANCE = "propertyMaintenance",
    PURCHASE_CONSUMABLES = "purchaseConsumables", PURCHASE_FERTILIZER = "purchaseFertilizer", PURCHASE_FUEL = "purchaseFuel",
    PURCHASE_PALLETS = "purchasePallets", PURCHASE_SEEDS = "purchaseSeeds", PURCHASE_WATER = "purchaseWater",
    VEHICLE_RUNNING_COSTS = "vehicleRunningCost", HARVEST_INCOME = "harvestIncome", SOLD_PRODUCTS = "soldProducts",
    SOLD_MILK = "soldMilk", VEHICLE_REPAIR = "vehicleRepair", SHOP_VEHICLE_BUY = "newVehiclesCost", LOAN = "loan" }) do
    MoneyType[name] = { statistic = statistic, title = "finance_" .. statistic }
end
function MoneyType.register(statistic, title) local entry = { statistic = statistic, title = title } table.insert(MoneyType.registered, entry) return entry end
bookings = {}
FSBaseMission = { INGAME_NOTIFICATION_INFO = { 1 }, INGAME_NOTIFICATION_CRITICAL = { 2 } }
function FSBaseMission.addMoney(mission, amount, farmId, moneyType)
    farms[farmId].money = farms[farmId].money + amount
    table.insert(bookings, { amount = amount, farmId = farmId, statistic = moneyType.statistic, title = moneyType.title })
end

-- game classes with the functions the mod wraps
FSCareerMissionInfo = { saveToXMLFile = noop }
TypeManager = { validateTypes = noop }
PlayerInputComponent = { registerGlobalPlayerActionEvents = noop }
WorkshopScreen = { setVehicle = noop }
FillType = { UNKNOWN = 0, DIESEL = 1, DEF = 2, ELECTRICCHARGE = 3, METHANE = 4, SEEDS = 5 }
EconomyManager = { DEFAULT_RUNNING_LEASING_FACTOR = 0.001, PER_DAY_LEASING_FACTOR = 0.01 }
VehiclePropertyState = { NONE = 0, OWNED = 1, LEASED = 2, MISSION = 3 }
Motorized = { DAMAGED_USAGE_INCREASE = 0.3 }
--- Burns fuel and lets a helper buy what it needs, like the game does.
function Motorized.updateConsumers(vehicle, dt)
    for _, consumer in pairs(vehicle.spec_motorized.consumers) do
        local liters = consumer.usage * dt
        vehicle.burnt = (vehicle.burnt or 0) + liters
        if vehicle.helperBuysFuel then
            g_currentMission:addMoney(-liters * 1.5 * 2, vehicle.ownerFarmId, MoneyType.PURCHASE_FUEL, true)
        end
    end
end
function Motorized.getSpecValuePower() return 100 end
SowingMachine = { onEndWorkAreaProcessing = function(vehicle) g_currentMission:addMoney(-80, vehicle.ownerFarmId, MoneyType.PURCHASE_SEEDS, true) end }
Sprayer = { getExternalFill = function(vehicle) g_currentMission:addMoney(-70, vehicle.ownerFarmId, MoneyType.PURCHASE_FERTILIZER, true) return 5, 10 end }
TreePlanter = { onUpdateTick = noop, createTree = noop }
PalletFiller = { onCreatePalletFinished = noop }
Wearable = { repairVehicle = function(vehicle)
    if vehicle.isServer then g_currentMission:addMoney(-vehicle:getRepairPrice(), vehicle.ownerFarmId, MoneyType.VEHICLE_REPAIR, true) end
    vehicle.damage = 0
end }
Baler = { onPostLoad = noop }
BaleWrapper = { onPostLoad = noop }
ConsumableRefillEvent = { run = function(event) g_currentMission:addMoney(-200, event.object.ownerFarmId, MoneyType.PURCHASE_CONSUMABLES, true) end }
AIJob = {
    updateCost = function(job, dt) g_currentMission:addMoney(-dt * 0.01, job.farmId, MoneyType.AI, true) end,
    stop = noop,
}
activeJobs = {}
AISystem = { getActiveJobs = function() return activeJobs end, startJob = function(_, job, farmId)
    job.farmId = farmId
    table.insert(activeJobs, job)
    return true
end }
AIMessageType = { OK = 1, ERROR = 2 }
AIMessageSuccessStoppedByUser = {}
function newMessage(kind, isByUser) return { getType = function() return kind end, isa = function(_, class) return isByUser == true and class == AIMessageSuccessStoppedByUser end } end
ProductionChainManager = {}
function ProductionChainManager:addProductionPoint(point) table.insert(self.productionPoints, point) return true end
function ProductionChainManager:removeProductionPoint(point)
    for i, other in ipairs(self.productionPoints) do if other == point then table.remove(self.productionPoints, i) end end
end
function ProductionChainManager:getProductionPointsForFarmId(farmId)
    local points = {}
    for _, point in ipairs(self.productionPoints) do if point.ownerFarmId == farmId then table.insert(points, point) end end
    return points
end
Vehicle = { xmlSchemaSavegame = { paths = {}, register = function(self, _, path) self.paths[path] = true end } }
function Vehicle.calculateSellPrice(storeItem, age, operatingTime, price) return price * math.max(0.1, 0.8 - age * 0.01 - operatingTime / 3600000 * 0.001) end
StoreItemUtil = { loadSpecsFromXML = function(item) item.specs = { power = 150, weight = 8000 } end }
g_storeManager = {
    getItemByXMLFilename = function(_, name) return { name = name, categoryName = "TRACTORSM", brandIndex = 1, price = 100000, specs = { power = 150 } } end,
    getCategoryByName = function(_, name) return { name = name, title = "Medium Tractors" } end,
}
g_brandManager = { getBrandByIndex = function() return { title = "Brand" } end }
g_fillTypeManager = {
    getFillTypeNameByIndex = function(_, index) for name, value in pairs(FillType) do if value == index then return name end end end,
    getFillTypeByName = function(_, name) return { name = name, title = name } end,
}

-- specializations
SpecializationUtil = {}
function SpecializationUtil.hasSpecialization() return true end
function SpecializationUtil.registerEventListener(vehicleType, name, class)
    assert(class[name] ~= nil, "missing listener " .. name)
    vehicleType.listeners[name] = vehicleType.listeners[name] or {}
    table.insert(vehicleType.listeners[name], class[name])
end
function SpecializationUtil.registerOverwrittenFunction(vehicleType, name, func)
    assert(vehicleType.functions[name] ~= nil and func ~= nil, "can not overwrite " .. name)
    vehicleType.functions[name] = Utils.overwrittenFunction(vehicleType.functions[name], func)
end
specClasses = {}

-- vehicles
vehicles = {}
local function createType(addSpecs)
    local functions = {
        getRepairPrice = function(self) return self.damage * self.price * 0.1 end,
        getRepaintPrice = function(self) return self.price * 0.01 end,
        repairVehicle = Wearable.repairVehicle,
        updateDamageAmount = function(self, dt) return dt * 0.001 end,
        getWearMultiplier = function() return 1 end,
        showInfo = noop,
        getOwnerFarmId = function(self) return self.ownerFarmId end,
        getPrice = function(self) return self.price end,
        getSellPrice = function(self) return Vehicle.calculateSellPrice(nil, self.age, self.operatingTime, self.price) - self:getRepairPrice() end,
        getFullName = function(self) return self.name end,
        getName = function(self) return self.name end,
        getImageFilename = function(self) return "data/store_" .. self.name .. ".png" end,
        getUniqueId = function(self) return self.uniqueId end,
        getDamageAmount = function(self) return self.damage end,
        getWearTotalAmount = function() return 0.1 end,
        getDirtAmount = function() return 0.2 end,
        getVehicleDamage = function(self) return self.damage end,
        getTotalMass = function() return 8 end,
        getIsEntered = function(self) return self.isEntered == true end,
        getNextDirtyFlag = function() return 4 end,
        raiseDirtyFlags = function(self) self.isDirty = true end,
        clearActionEventsTable = noop,
        addActionEvent = function(_, _, action, target, callback) assert(action ~= nil and callback ~= nil) return true, 7 end,
        getFillUnitFillLevel = function(self) return self.fuelLevel or 100 end,
        getFillUnitCapacity = function() return 400 end,
        getConsumerFillUnitIndex = function(_, fillType) return fillType == FillType.DIESEL and 1 or nil end,
        getFillUnits = function() return {} end,
        getLastSpeed = function() return 12 end,
        getAttacherVehicle = function(self) return self.rootVehicle ~= self and self.rootVehicle or nil end,
        getChildVehicles = function(self) return self.children end,
        getIsAIActive = function() return false end,
        getIsMotorStarted = function() return true end,
        getControllerName = function() return "Player" end,
    }
    local vehicleType = { listeners = {}, functions = functions }
    for _, class in ipairs(addSpecs and specClasses or {}) do
        if class.registerOverwrittenFunctions ~= nil then class.registerOverwrittenFunctions(vehicleType) end
        class.registerEventListeners(vehicleType)
    end
    return vehicleType
end
function raise(vehicle, name, ...)
    for _, listener in ipairs(vehicle.type.listeners[name] or {}) do listener(vehicle, ...) end
end
function addVehicle(id, farmId, d, savegame)
    local vehicle = d or {}
    vehicle.type = createType(vehicle.isPallet ~= true)
    for name, func in pairs(vehicle.type.functions) do vehicle[name] = func end
    vehicle.ownerFarmId, vehicle.uniqueId = farmId, "vehicle" .. id
    vehicle.name, vehicle.price = vehicle.name or "Tractor " .. id, vehicle.price or 100000
    vehicle.age, vehicle.operatingTime = vehicle.age or 12, vehicle.operatingTime or 36000000
    vehicle.damage, vehicle.propertyState = vehicle.damage or 0, vehicle.propertyState or VehiclePropertyState.OWNED
    vehicle.configFileName, vehicle.rootNode = "data/vehicle" .. id .. ".xml", id
    vehicle.isServer, vehicle.isClient = g_server ~= nil, g_dedicatedServer == nil
    vehicle.lifetime = 600
    if not vehicle.isTool then
        vehicle.spec_motorized = vehicle.spec_motorized or { smoothedLoadPercentage = 0.5,
            motor = { minRpm = 800, maxRpm = 2200, lastMotorRpm = 1500, peakMotorPower = 110, peakMotorPowerRotSpeed = 200 },
            consumers = { { fillUnitIndex = 1, fillType = FillType.DIESEL, permanentConsumption = true, usage = 0.00001, fillLevelToChange = 0 } } }
    end
    if vehicle.isTool then vehicle.spec_attachable = {} end
    vehicle.rootVehicle, vehicle.children = vehicle, { vehicle }
    networkObject(vehicle, id)
    table.insert(vehicles, vehicle)
    raise(vehicle, "onPreLoad", savegame)
    raise(vehicle, "onLoad", savegame)
    return vehicle
end
function attach(tool, vehicle) tool.rootVehicle = vehicle table.insert(vehicle.children, tool) end
function newJob(vehicle) return setmetatable({ vehicleParameter = { getVehicle = function() return vehicle end } }, { __index = AIJob }) end
function newInfoBox() return { lines = {}, addLine = function(self, key, value) table.insert(self.lines, key .. ": " .. value) end } end

-- farms, land and players
FarmManager = { SPECTATOR_FARM_ID = 0, SINGLEPLAYER_FARM_ID = 1 }
farms = {
    { farmId = 1, name = "North", money = 500000, loan = 100000, players = { 1 } },
    { farmId = 2, name = "South", money = 300000, loan = 0, players = { 2 } },
    { farmId = 3, name = "Empty", money = 900000, loan = 0, players = {} },
}
local farmByUser = { [10] = 1, [20] = 2, [30] = 1 }
g_farmManager = {
    getFarms = function() return farms end,
    getFarmById = function(_, id) return farms[id] end,
    getFarmByUserId = function(_, id) return farms[farmByUser[id]] end,
}
farmlands = { { id = 1, areaInHa = 10, price = 240000 }, { id = 2, areaInHa = 5, price = 0 }, { id = 3, areaInHa = 8, price = 100000 } }
owners = { 1, 1, 2 }
g_farmlandManager = {
    getFarmlandOwner = function(_, id) return owners[id] or 0 end,
    getFarmlands = function() return farmlands end,
    getPricePerHa = function() return 20000 end,
}
fields = { { farmland = farmlands[1], areaHa = 9 }, { farmland = farmlands[3], areaHa = 7 } }
g_fieldManager = { getFields = function() return fields end }
function getWorldTranslation(node) return node * 10, 0, 0 end

local function newConnection(name, isServer, isLocal)
    local connection = { name = name, sent = {} }
    function connection:getIsServer() return isServer end
    function connection:getIsLocal() return isLocal end
    function connection:sendEvent(event) table.insert(self.sent, event) end
    return connection
end
toServer = newConnection("server", true, false)
clientNorth = newConnection("north", false, false)
clientSouth = newConnection("south", false, false)
clientAdmin = newConnection("admin", false, false)
local users = { [clientNorth] = { 10, false }, [clientSouth] = { 20, false }, [clientAdmin] = { 30, true } }

production = { id = "bread", cyclesPerMonth = 100, cyclesPerHour = 10, cyclesPerMinute = 1, costsPerActiveMonth = 50, costsPerActiveHour = 5, costsPerActiveMinute = 0.5 }
bakery = networkObject({ ownerFarmId = 1, getUniqueId = function() return "placeable1" end, getName = function() return "Bakery" end,
    getOwnerFarmId = function(self) return self.ownerFarmId end, getSellPrice = function() return 50000 end }, 500)
productionPoint = { ownerFarmId = 1, owningPlaceable = bakery, productions = { production }, getName = function() return "Bakery" end }

notifications, broadcasts = {}, {}
environment = { currentMonotonicDay = 40, currentDay = 40, currentPeriod = 4, currentYear = 3, daysPerPeriod = 1, currentHour = 10, currentMinute = 30,
    getDayInPeriodFromDay = function() return 1 end }
g_currentMission = setmetatable({
    time = 0, isMasterUser = false, environment = environment,
    missionInfo = { savegameDirectory = "profile/savegame1", economicDifficulty = 2, fuelUsage = 2, isValid = true },
    missionDynamicInfo = { isMultiplayer = true },
    economyManager = { getCostPerLiter = function() return 2 end },
    vehicleSystem = { vehicles = vehicles },
    placeableSystem = { placeables = { bakery } },
    productionChainManager = setmetatable({ productionPoints = { productionPoint } }, { __index = ProductionChainManager }),
    aiSystem = setmetatable({}, { __index = AISystem }),
    indoorMask = { getIsIndoorAtWorldPosition = function(_, x) return x == 20 end },
    hud = { speedMeter = {}, addSideNotification = function(_, _, text) table.insert(notifications, text) end },
    userManager = {
        getUserByConnection = function(_, connection) return users[connection] ~= nil and { getIsMasterUser = function() return users[connection][2] end } or nil end,
        getUserIdByConnection = function(_, connection) return users[connection] ~= nil and users[connection][1] or nil end,
    },
    playerSystem = { players = { { farmId = 1, connection = clientNorth }, { farmId = 2, connection = clientSouth } } },
    getFarmId = function() return localFarmId end,
    getIsServer = function() return g_server ~= nil end,
    getIsClient = function() return g_dedicatedServer == nil end,
    addIngameNotification = function(_, _, text) table.insert(notifications, text) end,
}, { __index = FSBaseMission })
g_server = { broadcastEvent = function(_, event) table.insert(broadcasts, event) end }
g_client = { getServerConnection = function() return toServer end }
localFarmId = 1
g_localPlayer = { getCurrentVehicle = function() return currentVehicle end, getPosition = function() return 0, 0, 0 end }

-- texts
texts = {}
g_i18n = {
    hasText = function(_, key) return texts[key] ~= nil end,
    getText = function(_, key) return texts[key] or "Missing " .. key end,
    formatNumber = function(_, value, precision)
        assert(type(value) == "number" and value == value, "no number to format")
        return string.format("%." .. (precision or 0) .. "f", value)
    end,
    formatMoney = function(_, value) return string.format("%.0f EUR", value) end,
    formatPeriod = function(_, period) return "Month " .. tostring(period) end,
}

-- console and input
commands = {}
function addConsoleCommand(name, _, func, target)
    assert(commands[name] == nil, name .. " is there twice")
    commands[name] = function(...) return target[func](target, ...) end
end
function removeConsoleCommand(name) assert(commands[name] ~= nil) commands[name] = nil end
InputAction = { AO_BUCH = 1, HL_TOGGLE = 2 }
Input = { MOUSE_BUTTON_WHEEL_UP = 4, MOUSE_BUTTON_WHEEL_DOWN = 5, isMouseButtonPressed = function(button) return pressedButton == button end }
actionEvents = {}
g_inputBinding = {
    removeActionEventsByTarget = function(_, target) for i = #actionEvents, 1, -1 do if actionEvents[i].target == target then table.remove(actionEvents, i) end end end,
    registerActionEvent = function(_, action, target, callback)
        assert(action ~= nil and callback ~= nil)
        table.insert(actionEvents, { action = action, target = target, callback = callback })
        return true, #actionEvents
    end,
    setActionEventTextVisibility = noop, setActionEventTextPriority = noop,
}
listeners = {}
function addModEventListener(listener) table.insert(listeners, listener) end
function call(name, ...) for _, listener in ipairs(listeners) do if listener[name] ~= nil then listener[name](listener, ...) end end end

--- Starts the next month and runs enough frames for the work that is spread.
function frames(count, dt) for _ = 1, count or 1 do call("update", dt or 16) end end
function nextDay()
    environment.currentMonotonicDay = environment.currentMonotonicDay + 1
    g_messageCenter:publish(MessageType.DAY_CHANGED)
end
function nextMonth()
    nextDay()
    environment.currentPeriod = environment.currentPeriod % 12 + 1
    if environment.currentPeriod == 1 then environment.currentYear = environment.currentYear + 1 end
    g_messageCenter:publish(MessageType.PERIOD_CHANGED)
    frames(1)
end
function sumOf(statistic, farmId)
    local sum = 0
    for _, booking in ipairs(bookings) do
        if booking.statistic == statistic and (farmId == nil or booking.farmId == farmId) then sum = sum + booking.amount end
    end
    return sum
end
function near(a, b, tolerance) return math.abs(a - b) <= (tolerance or 0.01) end
