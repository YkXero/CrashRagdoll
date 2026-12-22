-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Ripple = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Ripple")) :: any

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Definitions = Shared:WaitForChild("Definitions"):WaitForChild("Game")
local AirConfig = require(Definitions:WaitForChild("Physics"):WaitForChild("AirConfig"))
local DamageConfig = require(Definitions:WaitForChild("Vehicle"):WaitForChild("DamageConfig"))
local GravityUtils = require(Shared:WaitForChild("Utils"):WaitForChild("Physics"):WaitForChild("GravityUtils"))
local GeometryUtils = require(Shared:WaitForChild("Utils"):WaitForChild("Math"):WaitForChild("GeometryUtils"))
local VehicleModel = require(Shared:WaitForChild("Game"):WaitForChild("Vehicle"):WaitForChild("VehicleModel"))

local CarPhysics = {}
CarPhysics.__index = CarPhysics

function CarPhysics.new(Vehicle: Model, Stats, Ignore: { Instance })
	local self = setmetatable({}, CarPhysics)
	self.Vehicle = Vehicle
	self.Stats = Stats
	self.Chassis = VehicleModel.GetChassis(Vehicle) :: BasePart
	self.Wheels = VehicleModel.GetWheels(Vehicle)
	self.Spin = 0
	self.Steer = Ripple.createMotion(0)
	self.Impulse = Vector3.zero
	self.GravityScale = 1
	self.Wrecked = false -- crashed (Slam): no steadying, weak suspension and grip, drags to a stop
	self.InAir = false
	self.Assist = 1 -- how much this flight is steadied (0..1), judged at takeoff

	self.RayParams = RaycastParams.new()
	self.RayParams.FilterType = Enum.RaycastFilterType.Exclude
	self.RayParams.FilterDescendantsInstances = Ignore
	self.RayParams.CollisionGroup = self.Chassis.CollisionGroup -- skips other players' things
	return self
end

--- SteerInput: -1 (left) .. 1 (right). ThrottleInput: -1 (brake / reverse) .. 1 (gas).
function CarPhysics:Step(DeltaTime: number, SteerInput: number, ThrottleInput: number)
	local Stats = self.Stats
	local Chassis = self.Chassis
	local Suspension = Stats.Suspension
	local WheelShare = Chassis.AssemblyMass / math.max(#self.Wheels, 1)
	local Reach = Suspension.RestLength + Stats.WheelRadius
	local Up = Chassis.CFrame.UpVector

	local Forward = Chassis.CFrame.LookVector
	local ForwardSpeed = Chassis.AssemblyLinearVelocity:Dot(Forward)
	local SpeedShare = math.clamp(math.abs(ForwardSpeed) / Stats.MaxSpeed, 0, 1)
	local FullLock = Stats.SteerAngle + (Stats.SteerAngleAtTopSpeed - Stats.SteerAngle) * SpeedShare
	self.Steer:spring(math.clamp(SteerInput, -1, 1) * FullLock, Stats.SteerSpring)
	local SteerAngle = self.Steer:step(DeltaTime)
	local Wreck = DamageConfig.Wreck
	local Grip = 1 - math.exp(-Stats.GripRate * (if self.Wrecked then Wreck.Grip else 1) * DeltaTime)
	local Stiffness = Suspension.Stiffness * (if self.Wrecked then Wreck.Suspension else 1)
	local CenterOfMass = Chassis.AssemblyCenterOfMass
	local Throttle = math.clamp(ThrottleInput, -1, 1)
	self.Spin += ForwardSpeed / Stats.WheelRadius * DeltaTime
	local Grounded = false
	local GroundNormal = Vector3.zero

	for _, Wheel in self.Wheels do
		local Hub = Wheel.Hub.WorldPosition
		local Hit = workspace:Raycast(Hub, -Up * Reach, self.RayParams)
		local Distance = if Hit then (Hit.Position - Hub).Magnitude else Reach
		local WheelYaw = if Wheel.Front then CFrame.Angles(0, -math.rad(SteerAngle), 0) else CFrame.identity
		local WheelFrame = Chassis.CFrame.Rotation * WheelYaw

		if Hit then
			Grounded = true
			GroundNormal += Hit.Normal
			local PointVelocity = Chassis:GetVelocityAtPosition(Hub)
			local Compression = Reach - Distance
			local Spring = Compression * Stiffness - PointVelocity:Dot(Up) * Suspension.Damping
			local Lift = Up * math.max(Spring, 0) * WheelShare * DeltaTime
			Chassis:ApplyImpulseAtPosition(Lift, Hub)

			local Side = WheelFrame.RightVector
			local Traction = -Side * PointVelocity:Dot(Side) * WheelShare * Grip
			local WheelForward = WheelFrame.LookVector
			local Rolling = PointVelocity:Dot(WheelForward)
			Traction += WheelForward * self:_Drive(Rolling, Throttle, DeltaTime) * WheelShare
			-- push at the centre of mass height, or the car rolls over
			local GripPoint = Hub + Up * Up:Dot(CenterOfMass - Hub)
			Chassis:ApplyImpulseAtPosition(Traction, GripPoint)
			self.Impulse += Lift + Traction
		end

		local HubLocal = Wheel.Hub.Position
		local Drop = Distance - Stats.WheelRadius
		Wheel.Mount.C0 = CFrame.new(HubLocal - Vector3.yAxis * Drop) * WheelYaw * CFrame.Angles(-self.Spin, 0, 0)
	end
	if Grounded then
		self:_SlopeGravity(GroundNormal.Unit, DeltaTime)
	end
	self:_Air(Grounded, DeltaTime)
end

--- 1 on the ground, lower in the air.
function CarPhysics:GetGravityScale(): number
	return self.GravityScale
end

--- On its wheels: weakens the share of gravity along the ground (Normal) to AirConfig.SlopeGravity.
function CarPhysics:_SlopeGravity(Normal: Vector3, DeltaTime: number)
	local Chassis = self.Chassis
	local Gravity = -Vector3.yAxis * workspace.Gravity
	local AlongSlope = Gravity - Normal * Gravity:Dot(Normal)
	local Impulse = -AlongSlope * (1 - AirConfig.SlopeGravity) * Chassis.AssemblyMass * DeltaTime
	Chassis:ApplyImpulse(Impulse)
	self.Impulse += Impulse
end

function CarPhysics:_Air(Grounded: boolean, DeltaTime: number)
	local Chassis = self.Chassis
	local InAir = not Grounded and not workspace:Raycast(Chassis.Position, -Vector3.yAxis * AirConfig.VehicleGround, self.RayParams)
	self.GravityScale = if InAir then AirConfig.VehicleGravity else 1
	if self.GravityScale ~= 1 then
		local Impulse = GravityUtils.Impulse(Chassis.AssemblyMass, self.GravityScale, DeltaTime)
		Chassis:ApplyImpulse(Impulse)
		self.Impulse += Impulse
	end
	if InAir and not self.InAir then
		self.Assist = self:_JudgeTakeoff()
		if self.Assist < 1 and not self.Wrecked then
			self:_Tumble(1 - self.Assist)
		end
	end
	self.InAir = InAir
	if InAir and not self.Wrecked and self.Assist > 0 then
		self:_KeepSteady(DeltaTime)
	end
end

--- 1 = clean takeoff, 0 = messy.
function CarPhysics:_JudgeTakeoff(): number
	local Steady = AirConfig.VehicleSteady
	local Chassis = self.Chassis
	local Spin = Chassis.CFrame:VectorToObjectSpace(Chassis.AssemblyAngularVelocity)
	local Tilt = math.deg(math.asin(math.clamp(Chassis.CFrame.RightVector.Y, -1, 1)))
	local Messy = math.max(
		math.abs(Spin.Z) / Steady.CleanRoll,
		math.abs(Tilt) / Steady.CleanTilt,
		math.abs(Spin.X) / Steady.CleanPitch
	)
	return math.clamp((Steady.Fade - Messy) / (Steady.Fade - 1), 0, 1)
end

--- A messy takeoff spins more and rolls toward the side it leans to.
function CarPhysics:_Tumble(Messy: number)
	local Steady = AirConfig.VehicleSteady
	local Chassis = self.Chassis
	local Frame = Chassis.CFrame
	local Spin = Frame:VectorToObjectSpace(Chassis.AssemblyAngularVelocity)
	local Boost = 1 + (Steady.MessySpin - 1) * Messy
	local Tilt = math.asin(math.clamp(Frame.RightVector.Y, -1, 1))
	local Roll = Spin.Z * Boost + Tilt * Steady.TiltRoll * Messy
	Chassis.AssemblyAngularVelocity = Frame:VectorToWorldSpace(Vector3.new(Spin.X * Boost, Spin.Y, Roll))
end

--- Levels the car in the air, nose along the flight path.
function CarPhysics:_KeepSteady(DeltaTime: number)
	local Steady = AirConfig.VehicleSteady
	local Chassis = self.Chassis
	local Frame = Chassis.CFrame
	local Look = Frame.LookVector
	local Heading = Vector3.new(Look.X, 0, Look.Z)
	if Heading.Magnitude < 1e-3 then
		return -- pointing straight up or down: no heading to keep
	end
	Heading = Heading.Unit
	local Velocity = Chassis.AssemblyLinearVelocity
	local Forward = Velocity:Dot(Heading)
	local MaxPitch = math.rad(Steady.MaxPitch)
	local Pitch = math.clamp(math.atan2(Velocity.Y * math.sign(Forward), math.abs(Forward)), -MaxPitch, MaxPitch)
	local Goal = CFrame.lookAlong(Vector3.zero, Heading * math.cos(Pitch) + Vector3.yAxis * math.sin(Pitch))
	local Axis, Angle = (Goal * Frame.Rotation:Inverse()):ToAxisAngle()
	local Spin = Chassis.AssemblyAngularVelocity
	local Target = Axis * Angle * Steady.Rate
	Target = Vector3.new(Target.X, Spin.Y, Target.Z)
	Chassis.AssemblyAngularVelocity = Spin:Lerp(Target, (1 - math.exp(-Steady.Response * DeltaTime)) * self.Assist)
end

--- The impulse applied since the last call (studs/s × mass), and starts summing again.
function CarPhysics:TakeImpulse(): Vector3
	local Impulse = self.Impulse
	self.Impulse = Vector3.zero
	return Impulse
end

--- Kicks the body on a hit. Roblox's own contact barely moves it.
function CarPhysics:Jolt(Point: Vector3, Push: Vector3, Strength: number)
	local Chassis: BasePart = self.Chassis
	if Push:Dot(Chassis.CFrame.UpVector) > 0.7 then
		return
	end
	local Jolt = DamageConfig.Jolt
	local Spin = Vector3.zero
	local Ahead = -Push * Vector3.new(1, 0, 1) -- the way it was going into what it hit
	if Ahead.Magnitude > 1e-3 then
		Spin += Vector3.new(0, 1, 0):Cross(Ahead.Unit) * Strength * Jolt.PitchPerSpeed
	end
	local Arm = Point - Chassis.AssemblyCenterOfMass
	if Arm.Magnitude > 1e-3 then
		local OffCentre = Arm:Cross(Push).Y / Arm.Magnitude -- -1..1
		Spin += Vector3.yAxis * OffCentre * Strength * Jolt.YawPerSpeed
	end
	if Spin.Magnitude > Jolt.Max then
		Spin = Spin.Unit * Jolt.Max
	end
	Chassis.AssemblyAngularVelocity += Spin
end

--- Crash into something solid (or stuck in a wall if Embed). Returns the speed lost.
function CarPhysics:Slam(Velocity: Vector3, Embed: boolean): number
	local Slam = DamageConfig.Slam
	local Chassis = self.Chassis
	self:Wreck()
	local Flat = Velocity * Vector3.new(1, 0, 1)
	local Speed = Flat.Magnitude
	if Speed < 1e-3 then
		return 0
	end
	local Ahead = Flat.Unit
	local Keep = if Embed then Slam.Embed else -Slam.Rebound
	local Hop = math.min(Speed * Slam.HopPerSpeed, Slam.MaxHop)
	Chassis.AssemblyLinearVelocity = Ahead * Speed * Keep + Vector3.yAxis * (Velocity.Y + Hop)
	local Pitch = math.min(Speed * Slam.PitchPerSpeed, Slam.MaxPitch) -- about Up × Ahead: rear up over the nose
	local Twist = math.min(Speed * Slam.TwistPerSpeed, Slam.MaxTwist) * (math.random() * 2 - 1)
	Chassis.AssemblyAngularVelocity += Vector3.new(0, 1, 0):Cross(Ahead) * Pitch + Vector3.yAxis * Twist
	return Speed * (1 - Keep)
end

--- Landed on its roof or side: keep sliding and tumbling.
function CarPhysics:Rollover(Before: Vector3)
	local Roll = DamageConfig.Rollover
	local Chassis = self.Chassis
	self:Wreck()
	local Flat = Before * Vector3.new(1, 0, 1)
	local Bounce = math.max(-Before.Y, 0) * Roll.Bounce
	Chassis.AssemblyLinearVelocity = Flat * Roll.Keep + Vector3.yAxis * math.max(Chassis.AssemblyLinearVelocity.Y, Bounce)
	local Speed = Flat.Magnitude
	local Over = if Speed > 1e-3
		then Vector3.new(0, 1, 0):Cross(Flat.Unit) * math.min(Speed * Roll.RollPerSpeed, Roll.MaxRoll)
		else Vector3.zero
	Chassis.AssemblyAngularVelocity += Over + GeometryUtils.RandomDirection() * Roll.Twist * math.random()
end

--- Crashed: a wreck from now on (no steadying in the air, sags, slides, drags to a stop).
function CarPhysics:Wreck()
	self.Wrecked = true
end

--- Wheel Id came off: it no longer holds the vehicle up or drives it.
function CarPhysics:RemoveWheel(Id: string)
	for Index, Wheel in self.Wheels do
		if Wheel.Id == Id then
			table.remove(self.Wheels, Index)
			return
		end
	end
end

--- Speed change along the wheel this step (studs/s) for its rolling speed and the throttle.
function CarPhysics:_Drive(Rolling: number, Throttle: number, DeltaTime: number): number
	local Stats = self.Stats
	local Stop = -Rolling -- the change that would bring the wheel to a standstill
	if Throttle == 0 then
		local Coast = (if self.Wrecked then DamageConfig.Wreck.Drag else Stats.CoastDecel) * DeltaTime
		return math.clamp(Stop, -Coast, Coast)
	end
	local Direction = math.sign(Throttle)
	if Rolling * Direction < -Stats.BrakeSpeed then
		local Brake = Stats.BrakeDecel * math.abs(Throttle) * DeltaTime
		return math.clamp(Stop, -Brake, Brake)
	end
	local Limit = if Direction > 0 then Stats.MaxSpeed else Stats.ReverseSpeed
	if Rolling * Direction >= Limit then
		return 0
	end
	local Acceleration = if Direction > 0 then Stats.Acceleration else Stats.ReverseAcceleration
	return Direction * math.min(Acceleration * math.abs(Throttle) * DeltaTime, Limit - Rolling * Direction)
end

function CarPhysics:Destroy()
	self.Steer:destroy()
end

return CarPhysics
