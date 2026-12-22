--!strict

-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local React = require(Packages:WaitForChild("react"))
local ReactRoblox = require(Packages:WaitForChild("react-roblox"))

-- MODULES
local App = require(script:WaitForChild("App"))

local UI = {}
UI.Root = nil :: any

function UI.Mount()
	if UI.Root then
		return
	end
	local PlayerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	UI.Root = ReactRoblox.createRoot(Instance.new("Folder"))
	-- portal, so the screens sit directly in PlayerGui
	UI.Root:render(ReactRoblox.createPortal(React.createElement(App), PlayerGui))
end

return UI
