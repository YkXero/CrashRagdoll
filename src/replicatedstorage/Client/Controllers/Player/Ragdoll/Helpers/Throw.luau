--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Definitions = Shared:WaitForChild("Definitions"):WaitForChild("Player")
local RagdollConfig = require(Definitions:WaitForChild("Ragdoll"):WaitForChild("RagdollConfig"))
local GeometryUtils = require(Shared:WaitForChild("Utils"):WaitForChild("Math"):WaitForChild("GeometryUtils"))

-- TYPES
type Tuning = { [string]: number }

-- Each one returns the body's velocity and its spin.
local Throw = {}

--- Carries on along Velocity, lifted and flipped forward.
function Throw.FromHit(Velocity: Vector3, Hit: Tuning): (Vector3, Vector3)
	local Speed = Velocity.Magnitude
	local Thrown = Velocity * Hit.Carry + Vector3.yAxis * math.min(Speed * Hit.LiftPerSpeed, Hit.MaxLift)
	local Flat = Velocity * Vector3.new(1, 0, 1)
	local Flip = if Flat.Magnitude > 1e-3
		then Vector3.new(0, 1, 0):Cross(Flat.Unit) * math.min(Speed * Hit.FlipPerSpeed, Hit.MaxFlip)
		else Vector3.zero
	return Thrown, Flip
end

--- Up, and along Direction. No Direction = a random way.
function Throw.FromCar(Speed: number, Launch: Tuning, Direction: Vector3?): (Vector3, Vector3)
	local Spin = math.min(Speed * Launch.TumblePerSpeed, Launch.MaxTumble)
	local Way, Tumble
	if Direction and Direction.Magnitude > 1e-3 then
		Way = Direction.Unit
		Tumble = Vector3.new(0, 1, 0):Cross(Way) * Spin -- head over heels the way it flies
	else
		local Angle = math.random() * math.pi * 2
		Way = Vector3.new(math.cos(Angle), 0, math.sin(Angle))
		Tumble = GeometryUtils.RandomDirection() * Spin
	end
	local Up = math.clamp(Speed * Launch.LiftPerSpeed, Launch.MinLift, Launch.MaxLift)
	return Way * Speed * Launch.Carry + Vector3.yAxis * Up, Tumble
end

--- Going through a wall throws you a bit randomly, more the faster you go.
function Throw.Scatter(Thrown: Vector3, Flip: Vector3, Speed: number): (Vector3, Vector3)
	local Wall = RagdollConfig.WallLaunch
	local Yaw = math.min(Speed * Wall.YawPerSpeed, Wall.MaxYaw) * (math.random() * 2 - 1)
	local Turned = CFrame.Angles(0, math.rad(Yaw), 0):VectorToWorldSpace(Thrown)
	local Flat = Turned * Vector3.new(1, 0, 1)
	if Flat.Magnitude > 1e-3 then
		local Pitch = math.min(Speed * Wall.PitchPerSpeed, Wall.MaxPitch) * math.random()
		Turned = CFrame.fromAxisAngle(Flat.Unit:Cross(Vector3.yAxis), math.rad(Pitch)):VectorToWorldSpace(Turned)
	end
	local Power = Wall.Power[1] + (Wall.Power[2] - Wall.Power[1]) * math.random()
	local Tumble = GeometryUtils.RandomDirection() * math.min(Speed * Wall.TumblePerSpeed, Wall.MaxTumble) * math.random()
	return Turned * Power, Flip + Tumble
end

return Throw
