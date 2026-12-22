--!strict

-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local ControllerManager = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("ControllerManager"))

-- MODULES
local Log = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Core"):WaitForChild("Logging"):WaitForChild("Log"))

-- CONSTANTS
local MANAGER_OPTIONS = {
	MaxRetries = 5,
	RetryInterval = 10,
	KickOnFailure = true,
}

local Controllers = {
	Manager = nil :: any, -- ControllerManager.Client, built in Start
}

function Controllers.Start()
	local Root = ReplicatedStorage:WaitForChild("Client"):WaitForChild("Controllers")
	local Game = Root:WaitForChild("Game")
	local Player = Root:WaitForChild("Player")

	-- every controller folder has to be listed here
	local Manager = ControllerManager.Client.new({
		-- Game
		Game:WaitForChild("Barrier"),
		Game:WaitForChild("Boost"),
		Game:WaitForChild("Breakable"),
		Game:WaitForChild("Hazard"),
		Game:WaitForChild("Traffic"),
		Game:WaitForChild("Vehicle"),

		-- Player
		Player:WaitForChild("Bones"),
		Player:WaitForChild("Camera"),
		Player:WaitForChild("Combo"),
		Player:WaitForChild("Ragdoll"),
		Player:WaitForChild("Results"),
	}, MANAGER_OPTIONS)
	Controllers.Manager = Manager

	Players.LocalPlayer.CharacterAdded:Connect(function(Character)
		Controllers.Load(Character)
	end)
	if Players.LocalPlayer.Character then
		Controllers.Load(Players.LocalPlayer.Character)
	end
end

function Controllers.Load(Character: Model)
	Controllers.Manager:Load(Character):catch(function(Err)
		Log.warn(`[Controllers] Load failed: {Err}`)
	end)
end

return Controllers
