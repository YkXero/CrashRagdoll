--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))

-- MODULES
local Bootstrap = ReplicatedStorage:WaitForChild("Client"):WaitForChild("Core"):WaitForChild("Bootstrap")
local Interface = require(Bootstrap:WaitForChild("Interface"))
local AssetPreload = require(Bootstrap:WaitForChild("AssetPreload"))
local Controllers = require(Bootstrap:WaitForChild("Controllers"))
local Sessions = require(Bootstrap:WaitForChild("Sessions"))
local UI = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("UI"))

local Loader = {}

function Loader.Start()
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end

	Interface.Configure()
	AssetPreload.Run()
	UI.Mount()
	Sessions.Start()
	-- Before the spawn request, so the CharacterAdded hook is in place for the first character.
	Controllers.Start()

	-- Connects to LoaderService on the server.
	local LoaderNetwork = Networker.client.new("LoaderService", Loader)
	LoaderNetwork:fire("Spawn")
end

return Loader
