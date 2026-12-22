--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local Janitor = require(Packages:WaitForChild("Janitor"))
local Signal = require(Packages:WaitForChild("Signal"))

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Definitions = Shared:WaitForChild("Definitions"):WaitForChild("Game")
local DamageConfig = require(Definitions:WaitForChild("Vehicle"):WaitForChild("DamageConfig"))
local VehicleModel = require(Shared:WaitForChild("Game"):WaitForChild("Vehicle"):WaitForChild("VehicleModel"))
local GeometryUtils = require(Shared:WaitForChild("Utils"):WaitForChild("Math"):WaitForChild("GeometryUtils"))
local MeshDents = require(Shared:WaitForChild("Utils"):WaitForChild("Instances"):WaitForChild("MeshDents"))

-- TYPES
type Piece = {
	Parts: { BasePart }, -- the first one is the piece itself; the rest go with it (a wheel's rim)
	Kind: string, -- DamageConfig.Health key
	Damage: number,
	Crushed: number, -- studs the crumple has reached into it (wheels)
	WheelId: string?,
}

-- CONSTANTS
local BELOW = 0.7 -- pushed this much along the vehicle's up: the hit came from underneath (down: the roof)
local CONTACT_MARGIN = 2 -- studs past the Body's box the contact ray looks
local SPAWN_GRACE = 0.5 -- seconds without hits at the start: the rider being pulled onto the seat jolts the vehicle

local Damage = {}
Damage.__index = Damage

function Damage.new(Vehicle: Model, Physics: any, Ignore: { Instance })
	local self = setmetatable({}, Damage)
	self.Vehicle = Vehicle
	self.Physics = Physics
	self.Chassis = VehicleModel.GetChassis(Vehicle) :: BasePart
	local Body = Vehicle:FindFirstChild("Body")
	self.Shell = (if Body and Body:IsA("BasePart") then Body else self.Chassis) :: BasePart -- the box contacts fall back on
	self.Janitor = Janitor.new()
	self.Dents = self.Janitor:Add(MeshDents.new(VehicleModel.GetDentParts(Vehicle), DamageConfig.Crush), "Destroy")
	self.Hit = self.Janitor:Add(Signal.new(), "Destroy") -- (Point, Push, Strength): every hit that does damage

	self.Pieces = {} :: { Piece }
	for _, Panel in VehicleModel.GetPanels(Vehicle) do
		table.insert(self.Pieces, { Parts = { Panel }, Kind = VehicleModel.GetPanelKind(Panel.Name), Damage = 0, Crushed = 0 })
	end
	for _, Wheel in VehicleModel.GetWheels(Vehicle) do
		local Parts = { Wheel.Part }
		local Rim = VehicleModel.GetRim(Vehicle, Wheel.Id)
		if Rim then
			table.insert(Parts, Rim)
		end
		table.insert(self.Pieces, { Parts = Parts, Kind = "Wheel", Damage = 0, Crushed = 0, WheelId = Wheel.Id })
	end
	self.Colliders = {} :: { BasePart }
	for _, Part in Vehicle:GetDescendants() do
		if Part:IsA("BasePart") and Part.CanCollide then
			table.insert(self.Colliders, Part)
		end
	end

	self.Wreckage = self.Janitor:Add(Instance.new("Folder"))
	self.Wreckage.Name = VehicleModel.WreckageFolder
	self.Wreckage.Parent = workspace
	local Exclude = table.clone(Ignore)
	table.insert(Exclude, self.Wreckage)
	self.RayParams = RaycastParams.new()
	self.RayParams.FilterType = Enum.RaycastFilterType.Exclude
	self.RayParams.FilterDescendantsInstances = Exclude
	self.RayParams.CollisionGroup = self.Chassis.CollisionGroup -- skips other players' things

	self.Wear = 0 :: number
	self.LastVelocity = self.Chassis.AssemblyLinearVelocity :: Vector3
	self.IgnoreUntil = os.clock() + SPAWN_GRACE
	return self
end

--- After every physics step: finds what hit the vehicle this step.
function Damage:Step(DeltaTime: number)
	local Chassis: BasePart = self.Chassis
	local Velocity = Chassis.AssemblyLinearVelocity
	local Before: Vector3 = self.LastVelocity
	self.LastVelocity = Velocity
	local Impulse: Vector3 = self.Physics:TakeImpulse()
	local Pushed = Impulse / math.max(Chassis.AssemblyMass, 1e-3)
	if DeltaTime <= 0 or os.clock() < self.IgnoreUntil then
		return
	end
	local Change = Velocity - Before - Pushed + Vector3.yAxis * workspace.Gravity * DeltaTime
	if Change.Magnitude < DamageConfig.MinImpact then
		return
	end
	local Push = Change.Unit
	self:_Hit(self:_ContactPoint(-Push), Push, Change.Magnitude, Before)
end

--- Damage taken so far (every hit's, summed).
function Damage:GetWear(): number
	return self.Wear
end

--- Called when we smash through a breakable.
function Damage:HitBreakable(Point: Vector3, Velocity: Vector3, Impact: number)
	self.IgnoreUntil = os.clock() + DamageConfig.BreakableGrace
	if Velocity.Magnitude > 1e-3 then
		self:_Hit(Point, -Velocity.Unit, Impact, Velocity)
	end
end

--- The vehicle's velocity was just set by code (CarPhysics:Slam), not by a hit: measure from it.
function Damage:Rebase()
	self.LastVelocity = self.Chassis.AssemblyLinearVelocity
end

--- A hit at Point pushing the vehicle along Push (unit), Impact studs/s; Before = its velocity before.
function Damage:_Hit(Point: Vector3, Push: Vector3, Impact: number, Before: Vector3)
	local Up = Push:Dot(self.Chassis.CFrame.UpVector)
	local Share = if Up > BELOW then DamageConfig.BelowShare elseif Up < -BELOW then DamageConfig.AboveShare else 1
	local Strength = (Impact - DamageConfig.MinImpact) * Share
	if Strength <= 0 then
		return
	end
	self.Wear = (self.Wear :: number) + Strength
	local Crush = DamageConfig.Crush
	local Depth = math.min(Strength * Crush.DepthPerSpeed, Crush.MaxDepth)
	local Radius = math.min(Crush.Width + Strength * Crush.WidthPerSpeed, Crush.MaxWidth)
	local Zone = Crush.MinZone + Depth * Crush.ZonePerDepth
	self.Dents:Crush(Point, Push, Depth, Zone, Radius)
	self:_Shake(Strength)

	local Spread = DamageConfig.Spread
	for Index = #self.Pieces, 1, -1 do
		local Piece: Piece = self.Pieces[Index]
		local Health = DamageConfig.Health[Piece.Kind]
		local Part = Piece.Parts[1]
		local Distance = GeometryUtils.DistanceToBox(Part.CFrame:PointToObjectSpace(Point), Vector3.zero, Part.Size)
		if not Health then
			continue
		end
		if Distance >= Radius then
			if Piece.WheelId then
				continue
			end
			Piece.Damage += Strength * Spread.PanelShare -- the shock through the body
		else
			Piece.Damage += Strength * (1 - Distance / Radius)
		end
		if Piece.WheelId and Distance < Radius and Up <= BELOW then
			Piece.Crushed += Damage._CrushAt(Part.Position, Point, Push, Depth, Zone, Radius)
		end
		if Piece.Damage >= Health or Piece.Crushed >= DamageConfig.WheelCrush then
			table.remove(self.Pieces, Index)
			self:_KnockOff(Piece, Before, Impact)
		end
	end
	self.Hit:Fire(Point, Push, Strength)
end

--- The rest of the body takes the hit too: a few small dents at random spots, more the harder it was.
function Damage:_Shake(Strength: number)
	local Spread = DamageConfig.Spread
	local Count = math.min(math.floor(Strength / Spread.SpeedPerDent), Spread.MaxDents)
	local Depth = math.min(Strength * Spread.DepthPerSpeed, Spread.MaxDepth)
	for _ = 1, Count do
		local Into = GeometryUtils.RandomDirection()
		self.Dents:Crush(self:_ShellPoint(Into), -Into, Depth, Spread.Zone, Spread.Width)
	end
end

--- Everything already badly damaged falls off.
function Damage:Wreck(Velocity: Vector3)
	local Share = DamageConfig.Wreck.LooseShare
	for Index = #self.Pieces, 1, -1 do
		local Piece: Piece = self.Pieces[Index]
		local Health = DamageConfig.Health[Piece.Kind]
		if Health and Piece.Damage >= Health * Share then
			table.remove(self.Pieces, Index)
			self:_KnockOff(Piece, Velocity, Velocity.Magnitude * Share)
		end
	end
end

--- How far a crush moves the point At. Same shape as MeshDents:Crush.
function Damage._CrushAt(At: Vector3, Point: Vector3, Push: Vector3, Depth: number, Zone: number, Width: number): number
	local Offset = At - Point
	local Behind = Offset:Dot(Push)
	local Side = (Offset - Push * Behind).Magnitude
	Behind = math.max(Behind, 0)
	if Behind >= Zone or Side >= Width then
		return 0
	end
	local Across = Side / Width
	return Depth * (1 - Behind / Zone) * (1 - Across * Across) ^ 2
end

--- Where the vehicle touched what pushed it, which lies along Into from its centre.
function Damage:_ContactPoint(Into: Vector3): Vector3
	local Shell: BasePart = self.Shell
	local Reach: number = self:_ShellReach(Into)
	local Hit = workspace:Raycast(Shell.Position, Into * (Reach + CONTACT_MARGIN), self.RayParams)
	return if Hit then Hit.Position else Shell.Position + Into * Reach
end

--- The point of the Body's box along Into (unit) from its centre.
function Damage:_ShellPoint(Into: Vector3): Vector3
	local Shell: BasePart = self.Shell
	local Reach: number = self:_ShellReach(Into)
	return Shell.Position + Into * Reach
end

--- Studs from the Body's centre to its box's surface along Into (unit).
function Damage:_ShellReach(Into: Vector3): number
	local Shell: BasePart = self.Shell
	local Local = Shell.CFrame:VectorToObjectSpace(Into)
	local Half = Shell.Size / 2
	return math.min(
		Half.X / math.max(math.abs(Local.X), 1e-6),
		Half.Y / math.max(math.abs(Local.Y), 1e-6),
		Half.Z / math.max(math.abs(Local.Z), 1e-6)
	)
end

--- Hides the piece's parts and throws a loose copy of them off.
function Damage:_KnockOff(Piece: Piece, Before: Vector3, Impact: number)
	if Piece.WheelId then
		self.Physics:RemoveWheel(Piece.WheelId)
	end
	local Loose = DamageConfig.Loose
	local Copies = {}
	for _, Part in Piece.Parts do
		local Copy = Part:Clone()
		Copy:ClearAllChildren()
		Copy.CFrame = Part.CFrame
		Copy.Anchored = false
		Copy.Massless = false
		Copy.CanCollide = true
		Copy.CanQuery = false
		Copy.CanTouch = false
		local Defaults = PhysicalProperties.new(Copy.Material)
		Copy.CustomPhysicalProperties = PhysicalProperties.new(
			Loose.Density,
			Defaults.Friction,
			Defaults.Elasticity,
			Defaults.FrictionWeight,
			Defaults.ElasticityWeight
		)
		for _, Collider in self.Colliders do
			local NoCollide = Instance.new("NoCollisionConstraint")
			NoCollide.Part0 = Copy
			NoCollide.Part1 = Collider
			NoCollide.Parent = Copy
		end
		table.insert(Copies, Copy)
		Part.Transparency = 1
	end
	local Root = Copies[1]
	for Index = 2, #Copies do
		local Weld = Instance.new("WeldConstraint")
		Weld.Part0 = Root
		Weld.Part1 = Copies[Index]
		Weld.Parent = Copies[Index]
	end
	for _, Copy in Copies do
		Copy.Parent = self.Wreckage
	end
	local Boost = if Piece.WheelId then Loose.WheelBoost else 1
	Root.AssemblyLinearVelocity = Before * Loose.Keep
		+ Vector3.yAxis * Loose.Lift * Impact * Boost
		+ GeometryUtils.RandomDirection() * Loose.Scatter * Impact * Boost
	local Spin = GeometryUtils.RandomDirection() * Loose.Spin * math.random()
	if Piece.WheelId then
		-- still turning as fast as the vehicle was rolling, about its axle: it rolls away when it lands
		local Frame = self.Chassis.CFrame
		Spin += Frame.RightVector * Before:Dot(Frame.LookVector) / math.max(Root.Size.Y / 2, 0.1)
	end
	Root.AssemblyAngularVelocity = Spin
end

function Damage:Destroy()
	self.Janitor:Destroy()
end

return Damage
