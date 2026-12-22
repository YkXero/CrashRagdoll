-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local Janitor = require(Packages.Janitor)
local Networker = require(Packages.Networker)

-- MODULES
local PlayerTracker = require(ReplicatedStorage.Shared.Utils.Players.PlayerTracker)
local LoaderConfig = require(script.Parent.Helpers.LoaderConfig)

local LoaderService = {}
LoaderService.__index = LoaderService

function LoaderService.new(Manager)
	local self = setmetatable({}, LoaderService)
	self.Manager = Manager
	self.Janitor = Janitor.new()

	self.LoadedPlayers = {} :: { [Player]: boolean }
	return self
end

function LoaderService:Initialize()
	-- Third argument = the ONLY methods clients may call.
	self.Networker = Networker.server.new("LoaderService", self, {
		self.Spawn,
	})

	self.Janitor:Add(PlayerTracker.new(function(Player, PlayerJanitor)
		self:_SetupPlayer(Player, PlayerJanitor)
	end, function(Player)
		self.LoadedPlayers[Player] = nil
	end), "Destroy")
end

--- Client -> server. One-time initial spawn (repeat calls are ignored, so no rate limit is needed).
function LoaderService:Spawn(Player: Player)
	if typeof(Player) ~= "Instance" or not Player:IsA("Player") or self.LoadedPlayers[Player] then
		return
	end
	self.LoadedPlayers[Player] = true

	self:_LoadCharacter(Player)
end

function LoaderService:IsLoaded(Player: Player): boolean
	return self.LoadedPlayers[Player] == true
end

--- Yields until the character has loaded.
function LoaderService:Respawn(Player: Player)
	assert(self.LoadedPlayers[Player], "Respawn before the first spawn")
	self:_LoadCharacter(Player)
end

--- No automatic respawn: a dead player stays dead until the game respawns them (retry button).
function LoaderService:_SetupPlayer(Player: Player, PlayerJanitor: any)
	PlayerJanitor:Add(Player.CharacterAdded:Connect(function(Character)
		local Humanoid = Character:WaitForChild("Humanoid") :: Humanoid

		-- falling off the map deletes the body but not the Humanoid, so kill it here
		local Root = Character:WaitForChild("HumanoidRootPart")
		Root.AncestryChanged:Connect(function()
			if not Root:IsDescendantOf(Character) and Humanoid.Health > 0 then
				Humanoid.Health = 0
			end
		end)
	end))
end

function LoaderService:_LoadCharacter(Player: Player)
	if LoaderConfig.StudioDefaultAvatar and RunService:IsStudio() then
		local Description = Instance.new("HumanoidDescription")
		local Color = LoaderConfig.DefaultAvatarColor
		Description.HeadColor = Color
		Description.TorsoColor = Color
		Description.LeftArmColor = Color
		Description.RightArmColor = Color
		Description.LeftLegColor = Color
		Description.RightLegColor = Color
		Player:LoadCharacterWithHumanoidDescriptionAsync(Description)
		Description:Destroy()
	else
		Player:LoadCharacterAsync()
	end
end

function LoaderService:Destroy()
	self.Janitor:Destroy()
	self.Networker:destroy()
end

return LoaderService
