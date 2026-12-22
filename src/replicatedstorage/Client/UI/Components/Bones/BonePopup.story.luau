--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local React = require(Packages:WaitForChild("react")) :: any
local ReactRoblox = require(Packages:WaitForChild("react-roblox")) :: any
local UILabs = require(Packages:WaitForChild("ui-labs")) :: any

-- MODULES
local BonePopup = require(script.Parent:WaitForChild("BonePopup"))

return UILabs.CreateReactStory({
	summary = "Break popup (LEFT FEMUR, +3 RIBS): pops in, holds, fades. Big = red (big breaks, the skull).",
	controls = {
		Label = UILabs.String("+3 RIBS"),
		Count = UILabs.Slider(3, 1, 50, 1),
		Big = UILabs.Boolean(false),
		Replay = UILabs.Boolean(false),
	},
	react = React,
	reactRoblox = ReactRoblox,
}, function(Props)
	local Controls = Props.controls
	-- A new key remounts the popup, so any change plays it again.
	local Key = `{Controls.Label}{Controls.Count}{Controls.Big}{Controls.Replay}`
	return React.createElement("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(70, 90, 120),
	}, {
		Layout = React.createElement("UIListLayout", {
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
		}),
		Padding = React.createElement("UIPadding", { PaddingTop = UDim.new(0, 40) }),
		[Key] = React.createElement(BonePopup, {
			Entry = { Id = -1, Label = Controls.Label, Count = Controls.Count, Big = Controls.Big },
		}),
	})
end)
