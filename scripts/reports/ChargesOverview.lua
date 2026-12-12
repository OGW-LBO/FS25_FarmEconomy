-- Collects what a farm pays to the state, to the bank and to its helpers.

ChargesOverview = {}

--- Numbers in the order of the network stream, switches are 1 or 0.
ChargesOverview.FIELDS = {
    "fleetEnabled", "fleetYearly", "fleetCount", "fleetIdle", "fleetSheltered", "fleetNext", "fleetMonthsToBill",
    "fleetYear", "fleetLastYear",
    "landEnabled", "landValue", "landHa", "landRate", "landNext", "landYear", "landLastYear",
    "interestEnabled", "interestBase", "interestRate", "interestNext", "interestLast", "interestYear", "interestLastYear",
    "loan", "loanYear", "loanLastYear",
    "helperEnabled", "helperFixed", "helperLevel", "helperFactor", "helperPrice", "helperRandom", "helperWorking", "helperFree",
    "helperMonth", "helperYear", "helperLastYear",
    "brakeEnabled", "brakeShare", "brakeIncome", "brakeToday", "brakeMinBalance", "brakeBalance",
    "cappingDay", "cappingRequested", "cappingCharged", "cappingByBalance", "day", "graceMonths",
}

--- Numbers received for the display by farm.
ChargesOverview.packets = {}

local function toNumber(isTrue)
    return isTrue and 1 or 0
end

local function addFleetTax(packet, farmId)
    local settings = EconomySettings.fleet
    packet.fleetEnabled = toNumber(settings.enabled)
    packet.fleetYearly = toNumber(FleetTaxBilling.isYearly())
    packet.fleetMonthsToBill = FleetTaxBilling.getMonthsToBill()
    local bill = FleetTax.calculate(FleetTaxBilling.getBilledMonths(), farmId)[farmId]
    if bill ~= nil then
        packet.fleetCount = bill.numVehicles
        packet.fleetIdle = bill.numIdle
        packet.fleetSheltered = bill.numSheltered
        packet.fleetNext = settings.enabled and bill.sum or 0
    end
end

local function addPropertyTax(packet, farmId)
    local value, _, hectares = PropertyTax.getLand(farmId)
    packet.landEnabled = toNumber(EconomySettings.economy.propertyTaxEnabled)
    packet.landRate = EconomySettings.economy.propertyTaxPerYear
    packet.landValue, packet.landHa = value, hectares
    packet.landNext = PropertyTax.getMonthlyTax(value)
end

local function addInterest(packet, farmId)
    local settings = EconomySettings.economy
    local interest, base = SavingsInterest.calculate(FarmAccess.getBalance(farmId), FarmAccess.getLoan(farmId))
    local last = SavingsInterest.getLastPayment(farmId)
    packet.interestEnabled = toNumber(settings.interestEnabled)
    packet.interestRate = settings.interestRate
    packet.interestBase = math.max(0, base)
    packet.interestNext = settings.interestEnabled and interest or 0
    packet.interestLast = last ~= nil and last.interest or 0
    packet.loan = FarmAccess.getLoan(farmId)
end

local function countHelpers(farmId)
    local count = 0
    for _, job in ipairs(g_currentMission.aiSystem:getActiveJobs()) do
        if job.startedFarmId == farmId then
            count = count + 1
        end
    end
    return count
end

local function addHelpers(packet, farmId)
    local settings = EconomySettings.helper
    packet.helperEnabled = toNumber(settings.isActive)
    packet.helperFixed = toNumber(HelperMarket.isFixedPrice())
    packet.helperLevel = settings.wageLevel
    packet.helperFactor = HelperMarket.getWageFactor()
    packet.helperPrice = HelperMarket.getPrice("fixedWage")
    packet.helperRandom = toNumber(settings.randomAvailability)
    packet.helperFree = toNumber(settings.freeSupplies)
    packet.helperWorking = countHelpers(farmId)
end

local function addBrake(packet, farmId)
    local settings = EconomySettings.economy
    packet.brakeEnabled = toNumber(settings.brakeEnabled)
    packet.brakeShare = settings.brakeShare
    packet.brakeMinBalance = settings.minBalance
    packet.brakeBalance = FarmAccess.getBalance(farmId)
    packet.brakeIncome = SafetyBrake.getDailyIncome(farmId)
    packet.brakeToday = SafetyBrake.getChargedToday(farmId)
    packet.graceMonths = settings.graceMonths
    packet.day = GameClock.getDay()
    local capping = SafetyBrake.getLastCapping(farmId)
    if capping ~= nil then
        packet.cappingDay = capping.day
        packet.cappingRequested = capping.requested
        packet.cappingCharged = capping.charged
        packet.cappingByBalance = toNumber(capping.reason == SafetyBrake.REASON_BALANCE)
    end
end

--- Sums of this year and of the year before from the cash book.
local function addYears(packet, farmId)
    local year = GameClock.getYear()
    for prefix, category in pairs({ fleet = MoneyTypes.SOURCE_FLEET_TAX, land = MoneyTypes.SOURCE_PROPERTY_TAX,
            interest = MoneyTypes.SOURCE_INTEREST }) do
        packet[prefix .. "Year"] = math.abs(CashBook.getCategorySum(farmId, category, year))
        packet[prefix .. "LastYear"] = math.abs(CashBook.getCategorySum(farmId, category, year - 1))
    end
    for prefix, group in pairs({ loan = "zinsen", helper = "loehne" }) do
        packet[prefix .. "Year"] = math.abs(CashBook.getGroupSum(farmId, group, year))
        packet[prefix .. "LastYear"] = math.abs(CashBook.getGroupSum(farmId, group, year - 1))
    end
    packet.helperMonth = math.abs(CashBook.getGroupSum(farmId, "loehne", year, GameClock.getPeriod()))
end

function ChargesOverview.createPacket(farmId)
    local packet = { farmId = farmId }
    for _, field in ipairs(ChargesOverview.FIELDS) do
        packet[field] = 0
    end
    addFleetTax(packet, farmId)
    addPropertyTax(packet, farmId)
    addInterest(packet, farmId)
    addHelpers(packet, farmId)
    addBrake(packet, farmId)
    addYears(packet, farmId)
    return packet
end

function ChargesOverview.request(farmId)
    FarmDataRequest.send(FarmDataRequest.CHARGES, farmId)
end

function ChargesOverview.receive(packet)
    ChargesOverview.packets[packet.farmId] = packet
    FarmTablet.onDataReceived(packet.farmId)
end

function ChargesOverview.start()
    FarmDataRequest.register(FarmDataRequest.CHARGES, ChargesOverview.createPacket, ChargesOverviewEvent, ChargesOverview.receive)
end

function ChargesOverview.reset()
    ChargesOverview.packets = {}
end
