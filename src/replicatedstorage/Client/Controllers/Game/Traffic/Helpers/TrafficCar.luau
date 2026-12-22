--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Ripple = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Ripple")) :: any

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Definitions = Shared:WaitForChild("Definitions"):WaitForChild("Game")
local TrafficConfig = require(Definitions:WaitForChild("Traffic"):WaitForChild("TrafficConfig"))
local VehicleModel = require(Shared:WaitForChild("Game"):WaitForChild("Vehicle"):WaitForChild("VehicleModel"))
local GeometryUtils = require(Shared:WaitForChild("Utils"):WaitForChild("Math"):WaitForChild("GeometryUtils"))

local TrafficCar = {}
TrafficCar.__index = TrafficCar

--- Builds a car from Template, unparented: Launch puts it on a lane.
function TrafficCar.new(Template: Model, Group: string)
	local self = setmetatable({}, TrafficCar)
	self.Template = Template
	self.Model = Template:Clone()
	self.Chassis = self.Model.PrimaryPart :: BasePart
	self.SpeedMotion = Ripple.createMotion(0)
	self.Lateral = Ripple.createMotion(0) -- studs sideways from the lane it started on
	self.RideHeight = TrafficCar._RideHeight(Template)
	local _, Size = Template:GetBoundingBox()
	self.Size = Size
	self.ChassisFromPivot = self.Model:GetPivot():ToObjectSpace(self.Chassis.CFrame)

	for _, Part in self.Model:GetDescendants() do
		if Part:IsA("BasePart") then
			Part.CollisionGroup = Group
			Part.CanTouch = false
			Part.Anchored = false
		end
	end

	local Mass = self.Chassis:GetMass() -- the only part with mass (VehicleModel); assembly mass reads 0 before parenting
	local Attachment = Instance.new("Attachment")
	Attachment.Name = "TrafficDrive"
	Attachment.Parent = self.Chassis
	-- drives by velocity: chasing a position lagged behind
	local Drive = Instance.new("LinearVelocity")
	Drive.Attachment0 = Attachment
	Drive.RelativeTo = Enum.ActuatorRelativeTo.World
	Drive.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	Drive.MaxForce = Mass * TrafficConfig.HoldAccel
	Drive.Parent = self.Chassis
	local Turn = Instance.new("AlignOrientation")
	Turn.Mode = Enum.OrientationAlignmentMode.OneAttachment
	Turn.Attachment0 = Attachment
	Turn.MaxTorque = Mass * TrafficConfig.HoldTurn
	Turn.Responsiveness = TrafficConfig.TurnResponse
	Turn.Parent = self.Chassis
	self.Drive, self.Turn = Drive, Turn
	return self
end

--- Puts the car at Start driving to Finish at Speed (a new car, or one back from the pool).
function TrafficCar:Launch(Start: Vector3, Finish: Vector3, Speed: number, Parent: Instance)
	self.Start = Start
	self.Direction = (Finish - Start).Unit
	self.Length = (Finish - Start).Magnitude
	self.Side = self.Direction:Cross(Vector3.yAxis).Unit
	self.Heading = CFrame.lookAt(Vector3.zero, self.Direction) -- forward = -Z, like the vehicle models
	self.Speed = Speed
	self.SpeedMotion:immediate(Speed)
	self.Lateral:immediate(0)
	self.Offset = 0 -- Lateral's value, kept so settled cars don't step their springs
	self.SlideSpeed = 0 -- studs/s sideways while changing lane
	self.Easing = false -- a lane change / speed ease is running
	self.Travelled = 0
	self.Wrecked = false
	self.WreckAge = 0
	self.SentVelocity = self.Direction * Speed -- last values written to Drive / Turn (constraint writes aren't free)
	self.SentHeading = self.Heading
	self.Drive.VectorVelocity = self.SentVelocity
	self.Turn.CFrame = self.Heading

	self.Model:PivotTo(CFrame.new(self:_Goal()) * self.Heading * self.ChassisFromPivot:Inverse())
	self.Model.Parent = Parent
	self.Chassis.AssemblyLinearVelocity = self.SentVelocity
	self.Chassis.AssemblyAngularVelocity = Vector3.zero
end

--- Whether it can go back to the pool: it reached its lane's end still driving (wrecks are spent).
function TrafficCar:CanReuse(): boolean
	return not self.Wrecked and self.Chassis.Parent ~= nil and self.Travelled >= self.Length
end

--- Off the map until it's launched again.
function TrafficCar:Park()
	self.Model.Parent = nil
end

--- Moves the car on. True once it should be removed (reached the lane's end, wreck too old, fell off).
function TrafficCar:Step(DeltaTime: number): boolean
	if not self.Chassis.Parent or self.Chassis.Position.Y < TrafficConfig.FallLimit then
		return true
	end
	if self.Wrecked then
		self.WreckAge += DeltaTime
		return self.WreckAge > TrafficConfig.WreckLifetime
	end
	if self.Easing then
		self.Speed = self.SpeedMotion:step(DeltaTime)
		self.Offset = self.Lateral:step(DeltaTime)
		self.SlideSpeed = self.Lateral:getVelocity() * 1000 -- Ripple velocities are per millisecond
		if self.SpeedMotion:isComplete() and self.Lateral:isComplete() then
			self.Easing = false
			self.SlideSpeed = 0
		end
	end
	local Slide = self.Side * self.SlideSpeed
	self.Travelled += self.Speed * DeltaTime
	if self.Travelled >= self.Length then
		return true
	end
	local Ahead = self.Direction * self.Speed + Slide
	-- turn the nose only part of the way: turning fully was too fast and wrecked the car
	local Nose = self.Direction * self.Speed + Slide * TrafficConfig.Avoid.Nose
	local Sliding = self.SlideSpeed ~= 0
	local Heading = if Sliding and Nose.Magnitude > 1e-3 then CFrame.lookAt(Vector3.zero, Nose) else self.Heading
	local Chassis = self.Chassis.CFrame
	local Off = self:_Goal() - Chassis.Position
	local Facing = Chassis.LookVector:Dot(Heading.LookVector)
	local Upright = Chassis.UpVector.Y
	local Limit = math.cos(math.rad(TrafficConfig.KnockAngle))
	if Off.Magnitude > TrafficConfig.KnockDistance or Facing < Limit or Upright < Limit then
		self:Wreck()
		return false
	end
	if Heading ~= self.SentHeading then
		self.SentHeading = Heading
		self.Turn.CFrame = Heading
	end
	local Velocity = Ahead + Off * TrafficConfig.PathGain
	if (Velocity - self.SentVelocity).Magnitude > TrafficConfig.VelocityStep then
		self.SentVelocity = Velocity
		self.Drive.VectorVelocity = Velocity
	end
	return false
end

--- Slides onto the lane Offset studs to the side of the one it started on, easing to Speed there.
function TrafficCar:ChangeLane(Offset: number, Speed: number)
	local Avoid = TrafficConfig.Avoid
	self.Lateral:spring(Offset, Avoid.LaneSpring)
	self.SpeedMotion:spring(Speed, Avoid.SpeedSpring)
	self.Easing = true
end

--- Whether it's still sliding over to another lane.
function TrafficCar:IsChangingLane(): boolean
	return math.abs(self.SlideSpeed) > 0.5
end

--- Knocked off: no more drive, plain physics from here.
function TrafficCar:Wreck()
	if self.Wrecked then
		return
	end
	self.Wrecked = true
	self.Drive:Destroy()
	self.Turn:Destroy()
end

--- A wreck removed early (TrafficController: too many on its highway): gone on its next Step.
function TrafficCar:Expire()
	self.WreckAge = math.huge
end

--- Whether Point is inside the car's box, grown by Margin studs.
function TrafficCar:Contains(Point: Vector3, Margin: number): boolean
	return GeometryUtils.IsInBox(Point, self.Chassis.CFrame, self.Size, Margin)
end

function TrafficCar:GetVelocity(): Vector3
	return self.Chassis.AssemblyLinearVelocity
end

--- Where the Chassis should be right now: on the lane, at ride height.
function TrafficCar:_Goal(): Vector3
	return self.Start + self.Direction * self.Travelled + self.Side * self.Offset + Vector3.yAxis * self.RideHeight
end

--- How high the Chassis sits above the ground the tires stand on.
function TrafficCar._RideHeight(Template: Model): number
	local Chassis = Template.PrimaryPart :: BasePart
	local Lowest = math.huge
	for _, Wheel in VehicleModel.GetWheels(Template) do
		Lowest = math.min(Lowest, Wheel.Part.Position.Y - Wheel.Part.Size.Y / 2)
	end
	if Lowest == math.huge then
		Lowest = Chassis.Position.Y - Chassis.Size.Y / 2
	end
	return Chassis.Position.Y - Lowest
end

function TrafficCar:Destroy()
	self.SpeedMotion:destroy()
	self.Lateral:destroy()
	self.Model:Destroy()
end

return TrafficCar
