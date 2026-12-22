--!strict

-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Janitor"))

local PlayerTracker = {}
PlayerTracker.__index = PlayerTracker

--- Calls OnJoin for everyone, already here or joining later. Their janitor is cleaned up when they leave.
function PlayerTracker.new(OnJoin: (Player: Player, PlayerJanitor: any) -> (), OnLeave: ((Player: Player) -> ())?)
	local self = setmetatable({}, PlayerTracker)
	self.Janitors = {} :: { [Player]: any }
	self.OnJoin = OnJoin
	self.OnLeave = OnLeave
	self.Connections = {
		Players.PlayerAdded:Connect(function(Player)
			self:_Add(Player)
		end),
		Players.PlayerRemoving:Connect(function(Player)
			self:_Remove(Player)
		end),
	}
	for _, Player in Players:GetPlayers() do
		self:_Add(Player)
	end
	return self
end

function PlayerTracker:_Add(Player: Player)
	if self.Janitors[Player] then
		return
	end
	local PlayerJanitor = Janitor.new()
	self.Janitors[Player] = PlayerJanitor
	self.OnJoin(Player, PlayerJanitor)
end

function PlayerTracker:_Remove(Player: Player)
	local PlayerJanitor = self.Janitors[Player]
	if PlayerJanitor then
		self.Janitors[Player] = nil
		PlayerJanitor:Destroy()
	end
	if self.OnLeave then
		self.OnLeave(Player)
	end
end

function PlayerTracker:Destroy()
	for _, Connection in self.Connections do
		Connection:Disconnect()
	end
	for _, PlayerJanitor in self.Janitors do
		PlayerJanitor:Destroy()
	end
	table.clear(self.Janitors)
end

return PlayerTracker
