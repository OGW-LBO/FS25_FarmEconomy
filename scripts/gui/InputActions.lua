-- Opens the farm computer and the panel for the helpers with their keys.

InputActions = {}

local ACTIONS = {
    { name = "AO_BUCH", open = function() FarmTablet.open() end },
    { name = "HL_TOGGLE", open = function() HelperDialog.open() end },
}

--- The game registers the actions of the player again whenever the input context changes.
function InputActions.register()
    for _, action in ipairs(ACTIONS) do
        g_inputBinding:removeActionEventsByTarget(action)
        local _, eventId = g_inputBinding:registerActionEvent(InputAction[action.name], action, action.open, false, true, false, true)
        g_inputBinding:setActionEventTextVisibility(eventId, false)
    end
end

local function onRegisterPlayerActions(inputComponent)
    if FarmEconomy.isRunning and inputComponent.player.isOwner then
        InputActions.register()
    end
end

PlayerInputComponent.registerGlobalPlayerActionEvents = Utils.appendedFunction(
    PlayerInputComponent.registerGlobalPlayerActionEvents, onRegisterPlayerActions)
