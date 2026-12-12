-- Adds the console commands of the modules and removes them again.

ConsoleCommands = {}

local names = {}

--- Adds a command. The function receives the arguments and returns the answer.
function ConsoleCommands.add(name, description, func, arguments)
    local target = {}
    function target:run(...)
        return func(...)
    end
    addConsoleCommand(name, description, "run", target, arguments)
    table.insert(names, name)
end

function ConsoleCommands.removeAll()
    for _, name in ipairs(names) do
        removeConsoleCommand(name)
    end
    names = {}
end

--- Returns "true" or "false" typed by the player as a value, or nil.
function ConsoleCommands.toBoolean(text)
    text = string.lower(tostring(text))
    if text == "true" or text == "1" or text == "on" then
        return true
    elseif text == "false" or text == "0" or text == "off" then
        return false
    end
    return nil
end
