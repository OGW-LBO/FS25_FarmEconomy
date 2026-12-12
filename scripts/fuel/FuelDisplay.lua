-- Shows the consumption below the speed in the speed meter. The Coworker HUD has a place of
-- its own for it and only asks for the values.

FuelDisplay = {}

local COWORKER_HUD = "FS25_CoworkerHUD"
local SMOOTHING_MS = 1500

--- Size and position in pixels of a speed meter with this height.
local METER_HEIGHT = 232
local FONT_SIZE = 11
local OFFSET_Y = -39

local function formatLiters(liters)
    return Formatter.number(liters, liters < 9.95 and 1 or 0) .. " l/h"
end

--- Averages the value over a short time, the load of the engine changes with every bump.
local function smooth(spec, liters)
    local display = spec.fuelDisplay
    if display == nil then
        display = { liters = liters, time = g_time }
        spec.fuelDisplay = display
    end
    local share = math.min(math.max((g_time - display.time) / SMOOTHING_MS, 0), 1)
    display.liters = display.liters + (liters - display.liters) * share
    display.time = g_time
    return display.liters
end

--- Returns the liters per hour, whether the team works, the name of the mode and the text to
--- show, or nil when there is nothing to show.
function FuelDisplay.getValues(vehicle)
    local settings = EconomySettings.economy
    if vehicle == nil or not settings.fuelEnabled or not settings.fuelDisplay then
        return nil
    end
    local _, liters = FuelUsage.getLitersPerHour(vehicle, false)
    if liters == nil then
        return nil
    end
    local isWorking = FuelUsage.isWorking(vehicle)
    liters = smooth(vehicle.spec_motorized, liters)
    return liters, isWorking, Formatter.text(isWorking and "ao_hud_spArbeit" or "ao_hud_spFahrt"), formatLiters(liters)
end

function FuelDisplay.draw()
    local hud = g_currentMission.hud
    if g_modIsLoaded[COWORKER_HUD] or g_localPlayer == nil or not hud.isVisible or hud.speedMeter.vehicle == nil then
        return
    end
    local liters, _, mode, text = FuelDisplay.getValues(g_localPlayer:getCurrentVehicle())
    if liters == nil then
        return
    end

    local speedMeter = hud.speedMeter
    local background = speedMeter.speedBg
    local scale = background.height / METER_HEIGHT
    local size = FONT_SIZE * scale
    local centerX = background.x + (speedMeter.speedGaugeCenterOffsetX or background.width / 2)
    local y = background.y + (speedMeter.speedGaugeCenterOffsetY or background.height / 2) + OFFSET_Y * scale
    mode = mode .. "  "
    local modeWidth = getTextWidth(size, mode)
    local x = centerX - (modeWidth + getTextWidth(size, text)) / 2

    setTextBold(false)
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextColor(unpack(HUD.COLOR.ACTIVE))
    renderText(x, y, size, mode)
    setTextColor(1, 1, 1, 1)
    renderText(x + modeWidth, y, size, text)
end
