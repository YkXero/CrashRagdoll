--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

-- MODULES
local Core = ReplicatedStorage:WaitForChild("Client"):WaitForChild("Core")
local InputActions = require(Core:WaitForChild("Input"):WaitForChild("InputActions"))

local function useScriptableBinding(ContextName: string, ActionName: string, BindingName: string, Neutral: any?)
	local BindingRef = React.useRef(nil :: InputBinding?)

	React.useEffect(function()
		local Alive = true
		-- GetBinding can yield (WaitForChild); effects must not.
		task.spawn(function()
			local Binding = InputActions.GetBinding(ContextName, ActionName, BindingName)
			if Alive then
				BindingRef.current = Binding
			end
		end)
		return function()
			Alive = false
			local Binding = BindingRef.current
			BindingRef.current = nil
			if Binding then
				Binding:Fire(if Neutral ~= nil then Neutral else 0)
			end
		end
	end, { ContextName, ActionName, BindingName })

	return React.useCallback(function(Value: any)
		local Binding = BindingRef.current
		if Binding then
			Binding:Fire(Value)
		end
	end, {})
end

return useScriptableBinding
