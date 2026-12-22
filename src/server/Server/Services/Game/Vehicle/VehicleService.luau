-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local Janitor = require(Packages.Janitor)
local Networker = require(Packages.Networker)

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Core.Logging.Log)
local VehicleConfig = require(Shared.Definitions.Game.Vehicle.VehicleConfig)
local VehicleModel = require(Shared.Game.Vehicle.VehicleModel)
local PlayerTracker = require(Shared.Utils.Players.PlayerTracker)

local VehicleService = {}
VehicleService.__index = VehicleService

function VehicleService.new(Manager)
	local self = setmetatable({}, VehicleService)
	self.Manager = Manager
	self.Janitor = Janitor.new()
	self.Vehicles = {} :: { [Player]: Model }
	return self
end

function VehicleService:Initialize()
	self.RagdollService = self.Manager:GetController("RagdollService")
	self.CollisionService = self.Manager:GetController("CollisionService")
	self.BreakableService = self.Manager:GetController("BreakableService")
	-- No client-callable methods: the client only receives Driving.
	self.Networker = Networker.server.new("VehicleService", self)

	local Folder = workspace:FindFirstChild(VehicleModel.Folder)
	if not Folder then
		Folder = Instance.new("Folder")
		Folder.Name = VehicleModel.Folder
		Folder.Parent = workspace
	end
	self.Folder = Folder

	self.Janitor:Add(PlayerTracker.new(function(Player, PlayerJanitor)
		PlayerJanitor:Add(Player.CharacterAdded:Connect(function()
			self:Despawn(Player)
		end))
	end, function(Player)
		self:Despawn(Player)
	end), "Destroy")
end

--- Spawns VehicleId under the player and seats them. False (with a reason) if it can't.
function VehicleService:Spawn(Player: Player, VehicleId: string): (boolean, string?)
	local Stats = VehicleConfig[VehicleId]
	if not Stats then
		return false, `unknown vehicle '{VehicleId}'`
	end
	local Template = ReplicatedStorage.Assets:FindFirstChild(VehicleModel.Folder)
	Template = Template and Template:FindFirstChild(Stats.Model)
	if not Template or not Template:IsA("Model") then
		return false, `no model Assets.{VehicleModel.Folder}.{Stats.Model}`
	end
	local Problem = VehicleModel.Validate(Template)
	if Problem then
		Log.warn(`[VehicleService] {Stats.Model}: {Problem}`)
		return false, Problem
	end
	local Character = Player.Character
	local Root = Character and Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not Character or not Root then
		return false, "no character"
	end

	self:Despawn(Player)
	local Vehicle = Template:Clone()
	Vehicle.Name = `{Player.Name}_{VehicleId}`
	local Chassis = VehicleModel.GetChassis(Vehicle) :: BasePart
	local Seat = VehicleModel.GetSeat(Vehicle) :: Attachment

	-- Seat on the character: the pivot that puts the seat where the root stands, facing its way.
	local Facing = Root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local Standing = CFrame.lookAt(Root.Position, Root.Position + (if Facing.Magnitude > 0.1 then Facing else Vector3.zAxis))
	local SeatFromPivot = Vehicle:GetPivot():ToObjectSpace(Chassis.CFrame * Seat.CFrame)
	Vehicle:PivotTo(Standing * SeatFromPivot:Inverse())

	Vehicle.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
	Vehicle:AddPersistentPlayer(Player)
	self.CollisionService:SetGroup(Vehicle, self.CollisionService:GetPlayerGroup(Player))
	self:_IgnoreRider(Vehicle, Character)
	Vehicle.Parent = self.Folder
	Chassis:SetNetworkOwner(Player)
	self.Vehicles[Player] = Vehicle

	self.BreakableService:Reset(Player)
	self.RagdollService:Ride(Player, Seat)
	-- send the name, the model may not have replicated yet
	self.Networker:fire(Player, "Driving", Vehicle.Name, VehicleId)
	return true
end

function VehicleService:Despawn(Player: Player)
	local Vehicle = self.Vehicles[Player]
	if Vehicle then
		self.Vehicles[Player] = nil
		Vehicle:Destroy()
	end
end

function VehicleService:GetVehicle(Player: Player): Model?
	return self.Vehicles[Player]
end

--- The rider's body never collides with its own vehicle.
function VehicleService:_IgnoreRider(Vehicle: Model, Character: Model)
	local Holder = Instance.new("Folder")
	Holder.Name = "RiderNoCollide"
	for _, VehiclePart in Vehicle:GetDescendants() do
		if VehiclePart:IsA("BasePart") and VehiclePart.CanCollide then
			for _, BodyPart in Character:GetChildren() do
				if BodyPart:IsA("BasePart") then
					local NoCollide = Instance.new("NoCollisionConstraint")
					NoCollide.Part0 = VehiclePart
					NoCollide.Part1 = BodyPart
					NoCollide.Parent = Holder
				end
			end
		end
	end
	Holder.Parent = Vehicle
end

function VehicleService:Destroy()
	for Player in self.Vehicles do
		self:Despawn(Player)
	end
	self.Janitor:Destroy()
	self.Networker:destroy()
end

return VehicleService
