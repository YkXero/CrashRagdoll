--!strict

-- SERVICES
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local Janitor = require(Packages:WaitForChild("Janitor"))

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local BoostConfig = require(Shared:WaitForChild("Definitions"):WaitForChild("Game"):WaitForChild("Boost"):WaitForChild("BoostConfig"))

local BoostController = {}
BoostController.__index = BoostController

function BoostController.new(Character: Model, Manager)
	local self = setmetatable({}, BoostController)
	self.Character = Character
	self.Manager = Manager
	self.Janitor = Janitor.new()
	return self
end

function BoostController:Initialize()
	self.VehicleController = self.Manager:GetController(self.Character, "VehicleController")
	self.Janitor:Add(RunService.PreSimulation:Connect(function(DeltaTime)
		self:_Step(DeltaTime)
	end))
end

function BoostController:_Step(DeltaTime: number)
	if DeltaTime <= 0 or not self.VehicleController:IsDriving() then
		return
	end
	local Vehicle = self.VehicleController:GetVehicle() :: Model
	local Chassis = Vehicle.PrimaryPart
	if not Chassis or not self:_OverPad(Chassis.Position) then
		return
	end
	local Forward = Chassis.CFrame.LookVector * Vector3.new(1, 0, 1)
	if Forward.Magnitude < 1e-3 then
		return
	end
	Forward = Forward.Unit
	local Velocity = Chassis.AssemblyLinearVelocity
	local Missing = BoostConfig.Speed - Velocity:Dot(Forward)
	if Missing > 0 then
		Chassis.AssemblyLinearVelocity = Velocity + Forward * math.min(BoostConfig.Accel * DeltaTime, Missing)
	end
end

--- Whether Point is over a boost pad (inside its footprint, up to Height above its surface).
function BoostController:_OverPad(Point: Vector3): boolean
	for _, Pad in CollectionService:GetTagged(BoostConfig.Tag) do
		if Pad:IsA("BasePart") and Pad:IsDescendantOf(workspace) then
			local Local = Pad.CFrame:PointToObjectSpace(Point)
			local Half = Pad.Size / 2
			local Above = Local.Y - Half.Y
			if math.abs(Local.X) <= Half.X and math.abs(Local.Z) <= Half.Z and Above >= -1 and Above <= BoostConfig.Height then
				return true
			end
		end
	end
	return false
end

function BoostController:Destroy()
	self.Janitor:Destroy()
end

return BoostController
