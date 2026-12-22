--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local React = require(Packages:WaitForChild("react")) :: any
local ReactRoblox = require(Packages:WaitForChild("react-roblox")) :: any
local UILabs = require(Packages:WaitForChild("ui-labs")) :: any

-- MODULES
local ComboMeter = require(script.Parent:WaitForChild("ComboMeter"))

return UILabs.CreateReactStory({
	summary = "x3 COMBO under the bones counter; the bar drains over the combo window.",
	controls = {
		Count = UILabs.Slider(3, 2, 30, 1),
		Refill = UILabs.Slider(0, 0, 10, 1),
	},
	react = React,
	reactRoblox = ReactRoblox,
}, function(Props)
	local Deadline = React.useMemo(function()
		return os.clock() + 1.5
	end, { Props.controls.Refill, Props.controls.Count })
	return React.createElement("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(70, 90, 120),
	}, {
		Layout = React.createElement("UIListLayout", {
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
		}),
		Padding = React.createElement("UIPadding", { PaddingTop = UDim.new(0, 40) }),
		Column = React.createElement("Frame", {
			Size = UDim2.fromOffset(520, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
		}, {
			Meter = React.createElement(ComboMeter, { Count = Props.controls.Count, Deadline = Deadline }),
		}),
	})
end)
