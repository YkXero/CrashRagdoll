--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local React = require(Packages:WaitForChild("react"))
local Ripple = require(Packages:WaitForChild("Ripple"))

local function useRippleMotion(Initial: number)
	local Binding, SetBinding = React.useBinding(Initial)
	local Motion = React.useMemo(function()
		return Ripple.createMotion(Initial, { start = true })
	end, {})

	React.useEffect(function()
		local Disconnect = Motion:onStep(function(Value)
			SetBinding(Value)
		end)
		return function()
			Disconnect()
			Motion:destroy()
		end
	end, {})

	return Binding, Motion
end

return useRippleMotion
