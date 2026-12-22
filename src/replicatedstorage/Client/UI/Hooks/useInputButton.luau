-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

-- MODULES
local Core = ReplicatedStorage:WaitForChild("Client"):WaitForChild("Core")
local InputActions = require(Core:WaitForChild("Input"):WaitForChild("InputActions"))

-- CONSTANTS
local BINDING_NAME = "Touch"

local function useInputButton(ContextName: string, ActionName: string)
	local Ref = React.useRef(nil)

	React.useEffect(function()
		local Alive = true
		local Bound: InputBinding? = nil
		local Button = Ref.current
		-- GetBinding can yield (WaitForChild); effects must not.
		task.spawn(function()
			local Binding = InputActions.GetBinding(ContextName, ActionName, BINDING_NAME)
			if Alive and Binding and Button then
				Binding.UIButton = Button
				Bound = Binding
			end
		end)
		return function()
			Alive = false
			if Bound and Bound.UIButton == Button then
				Bound.UIButton = nil
			end
		end
	end, { ContextName, ActionName })

	return Ref
end

return useInputButton
