--!strict

-- SERVICES
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local Janitor = require(Packages.Janitor)

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Core.Logging.Log)
local CollisionConfig = require(Shared.Definitions.Game.Collision.CollisionConfig)
local PlayerGroup = require(Shared.Game.Collision.PlayerGroup)
local PlayerTracker = require(Shared.Utils.Players.PlayerTracker)

-- One group per player, so ragdolls hit themselves but not other players.
local CollisionService = {}
CollisionService.__index = CollisionService

function CollisionService.new(Manager)
	local self = setmetatable({}, CollisionService)
	self.Manager = Manager
	self.Janitor = Janitor.new()
	return self
end

function CollisionService:Initialize()
	self:_RegisterGhostGroup()
	self:_RegisterPassThroughGroup()
	self.Janitor:Add(PlayerTracker.new(function(Player, PlayerJanitor)
		self:_AddPlayer(Player, PlayerJanitor)
	end, function(Player)
		self:_UnregisterPlayerGroup(Player)
	end), "Destroy")
end

--- The player's group name, or Default when there was no free group for them.
function CollisionService:GetPlayerGroup(Player: Player): string
	return PlayerGroup.Get(Player)
end

--- Puts Target (a part, or every part under a model / folder) in Group.
function CollisionService:SetGroup(Target: Instance, Group: string)
	if Target:IsA("BasePart") then
		Target.CollisionGroup = Group
	end
	for _, Part in Target:GetDescendants() do
		if Part:IsA("BasePart") then
			Part.CollisionGroup = Group
		end
	end
end

function CollisionService:_AddPlayer(Player: Player, PlayerJanitor: any)
	self:_RegisterPlayerGroup(Player)
	PlayerJanitor:Add(Player.CharacterAdded:Connect(function(Character)
		self:_AddCharacter(Player, PlayerJanitor, Character)
	end))
	if Player.Character then
		self:_AddCharacter(Player, PlayerJanitor, Player.Character)
	end
end

function CollisionService:_RegisterPlayerGroup(Player: Player)
	local Group = PlayerGroup.GetName(Player)
	if PhysicsService:IsCollisionGroupRegistered(Group) then
		return
	end
	if #PhysicsService:GetRegisteredCollisionGroups() >= PhysicsService:GetMaxCollisionGroups() then
		Log.warn(`[CollisionService] No free collision group for {Player.Name}; they stay in Default`)
		return
	end
	PhysicsService:RegisterCollisionGroup(Group)
	for _, Other in PhysicsService:GetRegisteredCollisionGroups() do
		local Name = Other.name
		if Name ~= Group and string.sub(Name, 1, #CollisionConfig.PlayerGroupPrefix) == CollisionConfig.PlayerGroupPrefix then
			PhysicsService:CollisionGroupSetCollidable(Group, Name, false)
		end
	end
	PhysicsService:CollisionGroupSetCollidable(Group, CollisionConfig.GhostGroup, false)
	PhysicsService:CollisionGroupSetCollidable(Group, CollisionConfig.PassThroughGroup, false)
end

function CollisionService:_RegisterGhostGroup()
	local Group = CollisionConfig.GhostGroup
	if not PhysicsService:IsCollisionGroupRegistered(Group) then
		PhysicsService:RegisterCollisionGroup(Group)
	end
	PhysicsService:CollisionGroupSetCollidable(Group, Group, false)
end

function CollisionService:_RegisterPassThroughGroup()
	local Group = CollisionConfig.PassThroughGroup
	if not PhysicsService:IsCollisionGroupRegistered(Group) then
		PhysicsService:RegisterCollisionGroup(Group)
	end
	PhysicsService:CollisionGroupSetCollidable(Group, CollisionConfig.GhostGroup, false)
end

function CollisionService:_AddCharacter(Player: Player, PlayerJanitor, Character: Model)
	local Group = self:GetPlayerGroup(Player)
	self:SetGroup(Character, Group)
	-- Indexed: the next character replaces this connection instead of piling up.
	PlayerJanitor:Add(Character.DescendantAdded:Connect(function(Descendant)
		if Descendant:IsA("BasePart") then
			Descendant.CollisionGroup = Group
		end
	end), "Disconnect", "Character")
end

function CollisionService:_UnregisterPlayerGroup(Player: Player)
	local Group = PlayerGroup.GetName(Player)
	if PhysicsService:IsCollisionGroupRegistered(Group) then
		PhysicsService:UnregisterCollisionGroup(Group)
	end
end

function CollisionService:Destroy()
	self.Janitor:Destroy()
end

return CollisionService
