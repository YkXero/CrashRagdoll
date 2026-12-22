--!strict

-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local Janitor = require(Packages:WaitForChild("Janitor"))

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Definitions = Shared:WaitForChild("Definitions")
local TrafficConfig = require(Definitions:WaitForChild("Game"):WaitForChild("Traffic"):WaitForChild("TrafficConfig"))
local VehicleConfig = require(Definitions:WaitForChild("Game"):WaitForChild("Vehicle"):WaitForChild("VehicleConfig"))
local PlayerGroup = require(Shared:WaitForChild("Game"):WaitForChild("Collision"):WaitForChild("PlayerGroup"))
local VehicleModel = require(Shared:WaitForChild("Game"):WaitForChild("Vehicle"):WaitForChild("VehicleModel"))
local RagdollRig = require(Shared:WaitForChild("Player"):WaitForChild("Ragdoll"):WaitForChild("RagdollRig"))
local Log = require(Shared:WaitForChild("Core"):WaitForChild("Logging"):WaitForChild("Log"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("Math"):WaitForChild("MathUtils"))
local Lanes = require(script.Parent.Helpers.Lanes)
local TrafficCar = require(script.Parent.Helpers.TrafficCar)

-- TYPES
type CarModel = { Template: Model }

-- CONSTANTS
local RESCAN = 2 -- seconds between looks for lanes while none are known
local RETRY = 0.5 -- seconds before a lane that couldn't start a car tries again
local CAST_MARGIN = 0.5 -- studs added to the sweep, so a hit is found before contact

local TrafficController = {}
TrafficController.__index = TrafficController

function TrafficController.new(Character: Model, Manager)
	local self = setmetatable({}, TrafficController)
	self.Character = Character
	self.Manager = Manager
	self.Janitor = Janitor.new()
	self.Cars = {} :: { any }
	self.Pool = {} :: { [Model]: { any } } -- parked cars by template, finished their lane unwrecked
	self.Lanes = {} :: { Lanes.Lane }
	self.Models = {} :: { CarModel }
	self.HitTimes = {} :: { [any]: number }
	self.LaneOf = {} :: { [any]: Lanes.Lane } -- the lane a car drives in now
	self.BaseOf = {} :: { [any]: Lanes.Lane } -- the lane it started in (its path is measured from it)
	self.SwitchAt = {} :: { [any]: number } -- earliest next lane change
	self.NextScan = 0
	self.Torso = RagdollRig.FindTorso(Character)
	self.Group = PlayerGroup.Get(Players.LocalPlayer)
	self.Live = self.Janitor:Add(Instance.new("Folder"))
	self.Live.Name = "Traffic"
	self.Live.Parent = workspace
	self.CastParams = RaycastParams.new()
	self.CastParams.FilterType = Enum.RaycastFilterType.Include
	return self
end

function TrafficController:Initialize()
	self.RagdollController = self.Manager:GetController(self.Character, "RagdollController")
	self.VehicleController = self.Manager:GetController(self.Character, "VehicleController")
	local Vehicles = ReplicatedStorage:WaitForChild("Assets"):WaitForChild(VehicleModel.Folder)
	for _, Id in TrafficConfig.Vehicles do
		local Stats = VehicleConfig[Id]
		local Template = Stats and Vehicles:FindFirstChild(Stats.Model)
		if Template and Template:IsA("Model") and not VehicleModel.Validate(Template) then
			table.insert(self.Models, { Template = Template })
		else
			Log.warn(`[TrafficController] No valid model for traffic vehicle '{Id}'`)
		end
	end
	if #self.Models == 0 then
		return
	end
	self.Janitor:Add(RunService.PreSimulation:Connect(function(DeltaTime)
		self:_Step(DeltaTime)
	end))
end

function TrafficController:_Step(DeltaTime: number)
	local Now = os.clock()
	if #self.Lanes == 0 and Now >= self.NextScan then
		self.NextScan = Now + RESCAN
		self.Lanes = Lanes.Find(Now)
	end
	local Here = self.Character:GetPivot().Position
	for _, Lane in self.Lanes do
		if Now >= Lane.NextStart then
			if self:_CanStart(Lane, Here) then
				self:_StartCar(Lane)
				Lane.NextStart = Now + MathUtils.RandomRange(TrafficConfig.Interval)
			else
				Lane.NextStart = Now + RETRY
			end
		end
	end
	local Wrecks = 0
	for Index = #self.Cars, 1, -1 do
		local Car = self.Cars[Index]
		if Car.Wrecked then
			Wrecks += 1
		end
		if Car:Step(DeltaTime) then
			if Car:CanReuse() then
				Car:Park()
				local Parked = self.Pool[Car.Template] or {}
				self.Pool[Car.Template] = Parked
				table.insert(Parked, Car)
			else
				Car:Destroy()
			end
			table.remove(self.Cars, Index)
			self.HitTimes[Car] = nil
			self.LaneOf[Car], self.BaseOf[Car], self.SwitchAt[Car] = nil, nil, nil
		end
	end
	if Wrecks > TrafficConfig.MaxWrecks then
		self:_LimitWrecks()
	end
	self:_Avoid(Now)
	self:_CheckVehicle(DeltaTime)
	self:_CheckHits(Now)
end

--- Past MaxWrecks on one highway, the oldest wrecks go (removed on their next Step).
function TrafficController:_LimitWrecks()
	local ByHighway = {} :: { [string]: { any } }
	for _, Car in self.Cars do
		local Lane = self.BaseOf[Car]
		if Car.Wrecked and Lane then
			local Wrecks = ByHighway[Lane.Highway] or {}
			ByHighway[Lane.Highway] = Wrecks
			table.insert(Wrecks, Car)
		end
	end
	for _, Wrecks in ByHighway do
		if #Wrecks > TrafficConfig.MaxWrecks then
			table.sort(Wrecks, function(A, B)
				return A.WreckAge > B.WreckAge
			end)
			for Index = 1, #Wrecks - TrafficConfig.MaxWrecks do
				Wrecks[Index]:Expire()
			end
		end
	end
end

--- Cars with a crash ahead in their lane move to a clear lane beside it.
function TrafficController:_Avoid(Now: number)
	local Crashes = self:_Crashes()
	if #Crashes == 0 then
		return
	end
	local Avoid = TrafficConfig.Avoid
	for _, Car in self.Cars do
		local Lane = self.LaneOf[Car]
		if Lane and not Car.Wrecked and Now >= (self.SwitchAt[Car] or 0) and not Car:IsChangingLane() then
			local Reach = math.max(Car.Speed * Avoid.Lookahead, Avoid.MinLookahead)
			if Lanes.IsBlocked(Car, Lane, Crashes, 0, Reach) then
				local Choice = Lanes.FindClear(Car, Lane, Crashes, self:_OtherCars(Car), Reach)
				if Choice then
					Car:ChangeLane((Choice.Start - self.BaseOf[Car].Start):Dot(Car.Side), Choice.Speed)
					self.LaneOf[Car] = Choice
					self.SwitchAt[Car] = Now + Avoid.Cooldown
				end
			end
		end
	end
end

--- Where the crashes are: wrecked traffic cars, and our vehicle once it has crashed.
function TrafficController:_Crashes(): { Vector3 }
	local Points = {}
	for _, Car in self.Cars do
		if Car.Wrecked then
			table.insert(Points, Car.Chassis.Position)
		end
	end
	local Vehicle = self.VehicleController:GetVehicle()
	if Vehicle and not self.VehicleController:IsDriving() then
		table.insert(Points, Vehicle:GetPivot().Position)
	end
	return Points
end

--- Where every driving car except Car is.
function TrafficController:_OtherCars(Car): { Vector3 }
	local Points = {}
	for _, Other in self.Cars do
		if Other ~= Car and not Other.Wrecked then
			table.insert(Points, Other.Chassis.Position)
		end
	end
	return Points
end

--- Our vehicle and a driving car about to run into each other hard: the rider is thrown off.
function TrafficController:_CheckVehicle(DeltaTime: number)
	-- holding together: the hit is just physics (and damage), we drive on
	if DeltaTime <= 0 or not self.VehicleController:IsDriving() or not self.VehicleController:IsWrecked() then
		return
	end
	local Vehicle = self.VehicleController:GetVehicle() :: Model
	local Chassis = Vehicle.PrimaryPart
	if not Chassis then
		return
	end
	local Crash = TrafficConfig.Crash
	local Ours = Chassis.AssemblyLinearVelocity
	local BoxCFrame, BoxSize = Vehicle:GetBoundingBox()
	for _, Car in self.Cars do
		if not Car.Wrecked and (Car.Chassis.Position - BoxCFrame.Position).Magnitude < Crash.Range then
			local Theirs = Car:GetVelocity()
			local Closing = Ours - Theirs
			local Speed = Closing.Magnitude
			if Speed >= Crash.MinImpact then
				self.CastParams.FilterDescendantsInstances = { Car.Model }
				local Distance = Speed * DeltaTime * Crash.Lookahead + CAST_MARGIN
				local Result = workspace:Blockcast(BoxCFrame, BoxSize, Closing.Unit * Distance, self.CastParams)
				if Result and -Closing:Dot(Result.Normal) >= Crash.MinImpact then
					Log.print(`[TrafficController] hit traffic at {math.round(-Closing:Dot(Result.Normal))} studs/s`)
					-- thrown the way we drive (forward, or back when reversing); barely moving, the way it pushed us
					local Way = Ours * Vector3.new(1, 0, 1)
					if Way.Magnitude < Crash.DriveSpeed then
						Way = Theirs * Vector3.new(1, 0, 1)
					end
					self.VehicleController:Rammed(Ours + Theirs * Crash.Carry, TrafficConfig.Launch, Way)
					return
				end
			end
		end
	end
end

function TrafficController:_CanStart(Lane: Lanes.Lane, Here: Vector3): boolean
	if #self.Cars >= TrafficConfig.MaxCars or (Here - Lane.Middle).Magnitude > TrafficConfig.ActiveRange then
		return false
	end
	for _, Car in self.Cars do
		if (Car.Chassis.Position - Lane.Start).Magnitude < TrafficConfig.MinGap then
			return false
		end
	end
	return true
end

function TrafficController:_StartCar(Lane: Lanes.Lane)
	local Picked = self.Models[math.random(#self.Models)]
	local Parked = self.Pool[Picked.Template]
	local Car = if Parked and #Parked > 0 then table.remove(Parked) else TrafficCar.new(Picked.Template, self.Group)
	Car:Launch(Lane.Start, Lane.End, Lane.Speed, self.Live)
	table.insert(self.Cars, Car)
	self.LaneOf[Car], self.BaseOf[Car] = Lane, Lane
end

--- A driving car running into our limp body throws it.
function TrafficController:_CheckHits(Now: number)
	local Torso = self.Torso
	if not Torso or self.RagdollController:GetState() ~= "Limp" then
		return
	end
	local Hit = TrafficConfig.Hit
	for _, Car in self.Cars do
		local Ready = Now - (self.HitTimes[Car] or -math.huge) > Hit.Cooldown
		if Ready and not Car.Wrecked and Car.Speed >= Hit.MinSpeed and Car:Contains(Torso.Position, Hit.Margin) then
			self.HitTimes[Car] = Now
			self.RagdollController:Rammed(Car:GetVelocity(), Hit, TrafficConfig.Launch)
		end
	end
end

function TrafficController:Destroy()
	for _, Car in self.Cars do
		Car:Destroy()
	end
	table.clear(self.Cars)
	for _, Parked in self.Pool do
		for _, Car in Parked do
			Car:Destroy()
		end
	end
	table.clear(self.Pool)
	self.Janitor:Destroy()
end

return TrafficController
