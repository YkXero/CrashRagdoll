--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

-- CONSTANTS
local DESIGN_HEIGHT = 1080
local MIN_SCALE = 0.55

local function usePx()
	local Camera = workspace.CurrentCamera
	local Scale, SetScale = React.useState(math.max(Camera.ViewportSize.Y / DESIGN_HEIGHT, MIN_SCALE))

	React.useEffect(function()
		local Connection = Camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			SetScale(math.max(Camera.ViewportSize.Y / DESIGN_HEIGHT, MIN_SCALE))
		end)
		return function()
			Connection:Disconnect()
		end
	end, {})

	return function(Size: number): number
		return math.round(Size * Scale)
	end
end

return usePx
