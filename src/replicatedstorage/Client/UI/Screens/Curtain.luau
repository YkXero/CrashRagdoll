-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local React = require(Packages:WaitForChild("react"))
local ReactCharm = require(Packages:WaitForChild("ReactCharm"))

-- MODULES
local Client = ReplicatedStorage:WaitForChild("Client")
local UI = Client:WaitForChild("UI")
local DesignTokens = require(UI:WaitForChild("Config"):WaitForChild("DesignTokens"))
local useRippleMotion = require(UI:WaitForChild("Hooks"):WaitForChild("useRippleMotion"))
local CourseState = require(Client:WaitForChild("State"):WaitForChild("Game"):WaitForChild("Course"):WaitForChild("CourseState"))

-- CONSTANTS
local Tokens = DesignTokens.Curtain

local function Curtain()
	local Closed = ReactCharm.useAtom(CourseState.Curtain)
	local Transparency, Motion = useRippleMotion(1)

	React.useEffect(function()
		Motion:spring(if Closed then 0 else 1, Tokens.Spring)
	end, { Closed })

	return React.createElement("ScreenGui", {
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = Tokens.DisplayOrder,
	}, {
		Black = React.createElement("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Tokens.Color,
			BackgroundTransparency = Transparency,
			BorderSizePixel = 0,
			Visible = Transparency:map(function(Value: number)
				return Value < 0.999
			end),
		}),
	})
end

return Curtain
