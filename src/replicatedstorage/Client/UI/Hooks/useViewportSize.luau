--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react")) :: any

--- Re-renders on any resize. usePx only does when the height changes the scale.
local function useViewportSize(): Vector2
	local Camera = workspace.CurrentCamera
	local Size, SetSize = React.useState(Camera.ViewportSize)

	React.useEffect(function()
		local Connection = Camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			SetSize(Camera.ViewportSize)
		end)
		SetSize(Camera.ViewportSize)
		return function()
			Connection:Disconnect()
		end
	end, {})

	return Size
end

return useViewportSize
