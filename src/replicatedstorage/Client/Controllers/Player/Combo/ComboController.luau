--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local Charm = require(Packages:WaitForChild("charm")) :: any
local Janitor = require(Packages:WaitForChild("Janitor"))

-- MODULES
local Definitions = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Definitions"):WaitForChild("Player")
local ComboConfig = require(Definitions:WaitForChild("Combo"):WaitForChild("ComboConfig"))
local State = ReplicatedStorage:WaitForChild("Client"):WaitForChild("State")
local BonesState = require(State:WaitForChild("Player"):WaitForChild("Bones"):WaitForChild("BonesState"))
local ComboState = require(State:WaitForChild("Player"):WaitForChild("Combo"):WaitForChild("ComboState"))
local CourseState = require(State:WaitForChild("Game"):WaitForChild("Course"):WaitForChild("CourseState"))

local ComboController = {}
ComboController.__index = ComboController

function ComboController.new(Character: Model, Manager)
	local self = setmetatable({}, ComboController)
	self.Character = Character
	self.Manager = Manager
	self.Janitor = Janitor.new()
	self.Hits = 0 -- body parts broken in the running combo
	self.LastHit = -math.huge
	self.FlightStart = nil :: number? -- os.clock() the body left the ground
	self.GroundAt = nil :: number? -- touched down at (the flight ends after LandTime)
	self.Turn = Vector3.zero -- radians turned about horizontal axes this flight
	self.Flips = 0
	ComboState.Reset()
	return self
end

function ComboController:Initialize()
	self.RagdollController = self.Manager:GetController(self.Character, "RagdollController")
	self.Janitor:Add(self.RagdollController.Thrown:Connect(function(RamSpeed: number?)
		self:_Thrown(RamSpeed)
	end))
	self.Janitor:Add(RunService.PostSimulation:Connect(function(DeltaTime)
		self:_Step(DeltaTime)
	end))
	self.Janitor:Add(Charm.subscribe(CourseState.Phase, function()
		if CourseState.Phase() ~= "Driving" then
			self:_End()
			self.FlightStart = nil
		end
	end))
end

--- Each broken body part adds one to the combo.
function ComboController:Hit(Parts: { string })
	if not ComboController._InRun() then
		return
	end
	local Headfirst = ComboConfig.Stunts.Headfirst
	if table.find(Parts, "Head") and self:_AirTime() >= Headfirst.MinAir then
		BonesState.AddStunt(Headfirst.Label)
	end
	self:_Add(#Parts)
end

function ComboController._InRun(): boolean
	return CourseState.Phase() == "Driving"
end

function ComboController:_Add(Hits: number)
	local Now = os.clock()
	if Now - self.LastHit > ComboConfig.Window then
		self.Hits = 0
	end
	self.Hits += Hits
	self.LastHit = Now
	ComboState.Set(self.Hits, Now + ComboConfig.Window)
end

function ComboController:_End()
	self.Hits = 0
	self.LastHit = -math.huge
	ComboState.Reset()
end

--- Seconds this flight has lasted (0 on the ground).
function ComboController:_AirTime(): number
	local Start = self.FlightStart
	return if Start then (self.GroundAt or os.clock()) - Start else 0
end

--- A car hit us: still flying from the last throw = a mid-air hit.
function ComboController:_Thrown(RamSpeed: number?)
	local MidAir = ComboConfig.Stunts.MidAir
	if RamSpeed and ComboController._InRun() and not self.GroundAt and self:_AirTime() >= MidAir.MinAir then
		BonesState.AddStunt(MidAir.Label)
	end
end

function ComboController:_Step(DeltaTime: number)
	if self.Hits > 0 and os.clock() - self.LastHit > ComboConfig.Window then
		self:_End()
	end
	if not ComboController._InRun() then
		return
	end
	if self.RagdollController:IsAirborne() then
		self:_Fly(DeltaTime)
	elseif self.FlightStart then
		local Now = os.clock()
		self.GroundAt = self.GroundAt or Now
		if Now - (self.GroundAt :: number) >= ComboConfig.LandTime then
			self:_Land()
		end
	end
end

--- Summed as a vector, so flailing back and forth doesn't count as a flip.
function ComboController:_Fly(DeltaTime: number)
	if not self.FlightStart then
		self.FlightStart = os.clock()
		self.Turn = Vector3.zero
		self.Flips = 0
	end
	self.GroundAt = nil
	local Torso = self.Character:FindFirstChild("UpperTorso") :: BasePart?
	if not Torso then
		return
	end
	local Spin = Torso.AssemblyAngularVelocity
	self.Turn += Vector3.new(Spin.X, 0, Spin.Z) * DeltaTime
	local Flips = math.floor(self.Turn.Magnitude / (2 * math.pi))
	if Flips > self.Flips then
		self.Flips = Flips
		BonesState.AddStunt(ComboConfig.Stunts.Flip.Labels[Flips] or `{Flips}X FLIP`)
	end
end

function ComboController:_Land()
	local Air = self:_AirTime()
	self.FlightStart = nil
	self.GroundAt = nil
	if Air >= ComboConfig.Stunts.Airtime.Min then
		BonesState.AddStunt(string.format("AIRTIME %.1fs", Air))
	end
end

function ComboController:Destroy()
	self.Janitor:Destroy()
end

return ComboController
