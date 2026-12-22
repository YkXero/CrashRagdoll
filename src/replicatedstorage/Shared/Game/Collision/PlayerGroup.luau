--!strict

-- SERVICES
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Definitions = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Definitions"):WaitForChild("Game")
local CollisionConfig = require(Definitions:WaitForChild("Collision"):WaitForChild("CollisionConfig"))

-- CONSTANTS
local DEFAULT_GROUP = "Default"

local PlayerGroup = {}

function PlayerGroup.GetName(Player: Player): string
	return CollisionConfig.PlayerGroupPrefix .. Player.UserId
end

--- The player's group, or Default when there was no free group for them.
function PlayerGroup.Get(Player: Player): string
	local Group = PlayerGroup.GetName(Player)
	return if PhysicsService:IsCollisionGroupRegistered(Group) then Group else DEFAULT_GROUP
end

return PlayerGroup
