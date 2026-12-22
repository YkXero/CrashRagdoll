--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Definitions = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Definitions"):WaitForChild("Game")
local AirConfig = require(Definitions:WaitForChild("Physics"):WaitForChild("AirConfig"))

local AirSteer = {}
AirSteer.__index = AirSteer

function AirSteer.new(BodyParts: { BasePart }, Torso: BasePart)
	local self = setmetatable({}, AirSteer)
	self.BodyParts = BodyParts
	self.Torso = Torso -- its spin is the body's spin
	self.Pushed = 0 -- studs/s pushed this flight
	return self
end

--- Back on the ground: the next flight can push again.
function AirSteer:Land()
	self.Pushed = 0
end

--- One step in the air with Input (Air.Steer: X = right, Y = forward).
function AirSteer:Step(Input: Vector2, DeltaTime: number)
	local Config = AirConfig.Steer
	if Input.Magnitude < Config.DeadZone then
		return
	end
	local Look = workspace.CurrentCamera.CFrame.LookVector
	local Flat = Vector3.new(Look.X, 0, Look.Z)
	if Flat.Magnitude < 1e-3 then
		return
	end
	local Forward = Flat.Unit
	local Right = Forward:Cross(Vector3.yAxis)
	local Strength = math.min(Input.Magnitude, 1)

	local Push = Vector3.zero
	local Room = Config.MaxPush - self.Pushed
	if Room > 0 then
		local Amount = math.min(Config.Push * Strength * DeltaTime, Room)
		Push = (Forward * Input.Y + Right * Input.X).Unit * Amount
		self.Pushed += Amount
	end

	-- W turns the top of the body forward (a dive), D rolls it right
	local Axis = (Forward * Input.X - Right * Input.Y).Unit
	local Along = self.Torso.AssemblyAngularVelocity:Dot(Axis)
	local MaxChange = Config.SpinAccel * DeltaTime
	local Spin = Axis * math.clamp(Config.Spin * Strength - Along, -MaxChange, MaxChange)
	self:_Move(Push, Spin)
end

--- Adds Push to every assembly and spins them all by Spin about the body's centre of mass.
function AirSteer:_Move(Push: Vector3, Spin: Vector3)
	local Roots = {} :: { BasePart }
	local Seen = {} :: { [BasePart]: boolean }
	local Mass, Weighted = 0, Vector3.zero
	for _, Part in self.BodyParts do
		local Root = Part.AssemblyRootPart
		if Root and not Seen[Root] and not Root.Anchored then
			Seen[Root] = true
			table.insert(Roots, Root)
			Mass += Root.AssemblyMass
			Weighted += Root.AssemblyCenterOfMass * Root.AssemblyMass
		end
	end
	if Mass <= 0 then
		return
	end
	local Centre = Weighted / Mass
	for _, Root in Roots do
		Root.AssemblyLinearVelocity += Push + Spin:Cross(Root.AssemblyCenterOfMass - Centre)
		Root.AssemblyAngularVelocity += Spin
	end
end

return AirSteer
