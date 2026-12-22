-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local Janitor = require(Packages.Janitor)
local Networker = require(Packages.Networker)

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local RagdollRig = require(Shared.Player.Ragdoll.RagdollRig)
local RagdollSeat = require(Shared.Player.Ragdoll.RagdollSeat)
local RateLimiter = require(Shared.Utils.Network.RateLimiter)
local PlayerTracker = require(Shared.Utils.Players.PlayerTracker)

-- CONSTANTS
local States = RagdollRig.States
local REPORT_LIMIT = { Capacity = 3, RefillPerSecond = 1 } -- StoodUp + Crashed calls per player
local GETUP_TIMEOUT = 3 -- seconds the owner has to report StoodUp

local RagdollService = {}
RagdollService.__index = RagdollService

function RagdollService.new(Manager)
	local self = setmetatable({}, RagdollService)
	self.Manager = Manager
	self.Janitor = Janitor.new()
	self.ReportLimiter = RateLimiter.new(REPORT_LIMIT)
	self.GetUpTokens = setmetatable({} :: { [Model]: number }, { __mode = "k" }) -- latest get-up per character
	return self
end

function RagdollService:Initialize()
	-- Third argument = the ONLY methods clients may call.
	self.Networker = Networker.server.new("RagdollService", self, {
		self.StoodUp,
		self.Crashed,
	})

	self.Janitor:Add(PlayerTracker.new(function(Player, PlayerJanitor)
		self:_SetupPlayer(Player, PlayerJanitor)
	end, function(Player)
		self.ReportLimiter:Forget(Player)
	end), "Destroy")
end

--- Goes limp, optionally thrown at Velocity (studs/s). False if there's no living character.
function RagdollService:Ragdoll(Player: Player, Velocity: Vector3?): boolean
	local Character = self:_GetLivingCharacter(Player)
	if not Character then
		return false
	end
	RagdollSeat.ReleaseSeat(Character)
	RagdollRig.SetPhysical(Character, true)
	RagdollRig.SetLimp(Character, true)
	RagdollRig.SetState(Character, States.Limp)
	self.Networker:fire(Player, "Ragdolled", Velocity)
	return true
end

--- Returns false if there's no living character.
function RagdollService:Ride(Player: Player, Seat: Attachment): boolean
	local Character = self:_GetLivingCharacter(Player)
	if not Character then
		return false
	end
	RagdollRig.SetPhysical(Character, true)
	RagdollRig.SetLimp(Character, false)
	RagdollSeat.HoldOnSeat(Character, Seat)
	RagdollRig.SetState(Character, States.Riding)
	self.Networker:fire(Player, "Riding")
	return true
end

--- Stands a ragdolled character back up where it lies. False if it isn't lying limp.
function RagdollService:GetUp(Player: Player): boolean
	local Character = self:_GetLivingCharacter(Player)
	if not Character or RagdollRig.GetState(Character) ~= States.Limp then
		return false
	end
	RagdollRig.SetState(Character, States.GettingUp)
	self.Networker:fire(Player, "GettingUp")
	local Token = (self.GetUpTokens[Character] or 0) + 1
	self.GetUpTokens[Character] = Token
	task.delay(GETUP_TIMEOUT, function()
		local Same = self.GetUpTokens[Character] == Token
		if Same and Character.Parent and RagdollRig.GetState(Character) == States.GettingUp then
			self:_FinishGetUp(Character)
		end
	end)
	return true
end

--- Client -> server. The owner's get-up finished; make the joints kinematic for everyone.
function RagdollService:StoodUp(Player: Player)
	if not self.ReportLimiter:Consume(Player) then
		return
	end
	local Character = self:_GetLivingCharacter(Player)
	if not Character or RagdollRig.GetState(Character) ~= States.GettingUp then
		return
	end
	self:_FinishGetUp(Character)
end

--- Client -> server. The owner fell off its vehicle and went limp; copy it for everyone.
function RagdollService:Crashed(Player: Player)
	if not self.ReportLimiter:Consume(Player) then
		return
	end
	local Character = self:_GetLivingCharacter(Player)
	if not Character or RagdollRig.GetState(Character) ~= States.Riding then
		return
	end
	RagdollSeat.ReleaseSeat(Character)
	RagdollRig.SetLimp(Character, true)
	RagdollRig.SetState(Character, States.Limp)
end

function RagdollService:_FinishGetUp(Character: Model)
	RagdollRig.SetPhysical(Character, false)
	RagdollRig.SetState(Character, nil)
end

function RagdollService:_GetLivingCharacter(Player: Player): Model?
	local Character = Player.Character
	local Humanoid = Character and Character:FindFirstChildOfClass("Humanoid")
	if not Humanoid or Humanoid.Health <= 0 then
		return nil
	end
	return Character
end

function RagdollService:_SetupPlayer(Player: Player, PlayerJanitor: any)
	PlayerJanitor:Add(Player.CharacterAdded:Connect(function(Character)
		RagdollRig.Prepare(Character)
	end))
	PlayerJanitor:Add(Player.CharacterAppearanceLoaded:Connect(function(Character)
		RagdollRig.Prepare(Character)
	end))
	if Player.Character then
		RagdollRig.Prepare(Player.Character)
	end
end

function RagdollService:Destroy()
	self.Janitor:Destroy()
	self.Networker:destroy()
end

return RagdollService
