--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

-- PACKAGES
local ControllerManager = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("ControllerManager"))

local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")

-- Every feature folder has to be listed here.
local Manager = ControllerManager.Server.new({
	-- Core
	Services.Core.Cmdr,

	-- Game
	Services.Game.Breakable,
	Services.Game.Course,
	Services.Game.Collision,
	Services.Game.Vehicle,

	-- Player
	Services.Player.Data,
	Services.Player.Loader,
	Services.Player.Ragdoll,
})
Manager:Load()
