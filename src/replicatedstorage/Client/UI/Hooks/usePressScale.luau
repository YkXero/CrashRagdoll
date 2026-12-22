--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

-- MODULES
local useRippleMotion = require(script.Parent:WaitForChild("useRippleMotion"))

-- TYPES
export type Options = {
	HoverScale: number,
	PressedScale: number,
	ButtonSpring: { [string]: number },
}

local function usePressScale(Options: Options)
	local Scale, Motion = useRippleMotion(1)
	local Hovered = React.useRef(false)

	local Events = React.useMemo(function()
		local function SpringTo(Goal: number)
			Motion:spring(Goal, Options.ButtonSpring)
		end
		return {
			[React.Event.MouseEnter] = function()
				Hovered.current = true
				SpringTo(Options.HoverScale)
			end,
			[React.Event.MouseLeave] = function()
				Hovered.current = false
				SpringTo(1)
			end,
			[React.Event.MouseButton1Down] = function()
				SpringTo(Options.PressedScale)
			end,
			[React.Event.MouseButton1Up] = function()
				SpringTo(if Hovered.current then Options.HoverScale else 1)
			end,
		}
	end, {})

	return Scale, Events
end

return usePressScale
