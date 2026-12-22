--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Log = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Core"):WaitForChild("Logging"):WaitForChild("Log"))

-- CONSTANTS
local WAIT_TIMEOUT = 10

local InputActions = {}

function InputActions.GetContext(ContextName: string): InputContext?
	local Root = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("ActionInputSystem")
	local Context = Root:WaitForChild(ContextName, WAIT_TIMEOUT)
	if not Context then
		Log.warn(`[InputActions] Missing InputContext '{ContextName}'`)
	end
	return Context :: InputContext?
end

function InputActions.GetAction(ContextName: string, ActionName: string): InputAction?
	local Context = InputActions.GetContext(ContextName)
	local Action = Context and Context:WaitForChild(ActionName, WAIT_TIMEOUT)
	if Context and not Action then
		Log.warn(`[InputActions] Missing InputAction '{ContextName}.{ActionName}'`)
	end
	return Action :: InputAction?
end

--- One binding of an action, by device name ("Keyboard" / "Gamepad" / "Touch"). Yields like GetAction.
function InputActions.GetBinding(ContextName: string, ActionName: string, BindingName: string): InputBinding?
	local Action = InputActions.GetAction(ContextName, ActionName)
	local Binding = Action and Action:WaitForChild(BindingName, WAIT_TIMEOUT)
	if Action and not Binding then
		Log.warn(`[InputActions] Missing InputBinding '{ContextName}.{ActionName}.{BindingName}'`)
	end
	return Binding :: InputBinding?
end

return InputActions
