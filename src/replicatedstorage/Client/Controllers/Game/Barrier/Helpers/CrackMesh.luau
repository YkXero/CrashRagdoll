--!strict

-- SERVICES
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared:WaitForChild("Core"):WaitForChild("Logging"):WaitForChild("Log"))
local MathUtils = require(Shared:WaitForChild("Utils"):WaitForChild("Math"):WaitForChild("MathUtils"))

-- TYPES
export type Settings = {
	Rays: { number },
	Width: number,
	Step: number,
	Wiggle: number,
	Branch: number,
	CraterShare: number,
	Crater: { number },
	Color: Color3,
	Core: Color3,
	Rim: Color3,
}
-- destroy both together
export type Crack = { Part: MeshPart, Mesh: EditableMesh }
type Node = { Plane: Vector2, Position: Vector3, Normal: Vector3, Along: number } -- Along: 0 root .. 1 tip
type Project = (Vector2, number) -> (Vector3?, Vector3?)
export type Cast = (Origin: Vector3, Direction: Vector3) -> (Vector3?, Vector3?) -- surface point, normal
type Path = { Vector2 } -- plane points, x along Right, y along Up
type Builder = {
	Mesh: EditableMesh,
	Frame: CFrame,
	Positions: { Vector3 }, -- local, by vertex id
	Faces: { { any } }, -- { a, b, c, colorA, colorB, colorC }
}

-- CONSTANTS
local PROBE = 1.5 -- studs: surface rays start this far out along the hit normal
local LIFT = 0.03 -- studs off the surface for the cracks (no flicker)
local CRATER_LIFT = 0.05 -- the crater sits over the cracks it starts
local CRATER_SIDES = 14
local CRATER_RINGS = 4 -- so the crater bends with the surface
local CRATER_SHADE = 1.6 -- colour from Core (centre) to Rim (edge): higher = dark deeper in only
local SPLIT_GAP = 0.04 -- studs a segment's middle may be off the surface before it's split
local MAX_SPLITS = 4 -- halvings per segment
local MIN_FACING = 0.25 -- a surface turned further than this from the hit (a corner) ends the crack
local TIP_BLEND = 0.65 -- crack tips fade this far toward the surface colour
local FADE_STEPS = 6
local MAX_DEPTH = 2 -- forks of forks

local CrackMesh = {}

--- Yields. nil if there's no mesh budget left or nothing landed on the surface.
function CrackMesh.Build(Point: Vector3, Normal: Vector3, Radius: number, Surface: Color3, Cast: Cast, Settings: Settings): Crack?
	local Right = Normal:Cross(Vector3.yAxis)
	if Right.Magnitude < 1e-3 then
		Right = Normal:Cross(Vector3.xAxis)
	end
	Right = Right.Unit
	local Up = Right:Cross(Normal).Unit
	local Mesh = AssetService:CreateEditableMesh()
	if not Mesh then
		return nil
	end
	local Builder: Builder = { Mesh = Mesh, Frame = CFrame.fromMatrix(Point, Right, Up), Positions = {}, Faces = {} }
	local Project: Project = function(Plane: Vector2, Lift: number): (Vector3?, Vector3?)
		local Guess = Point + Right * Plane.X + Up * Plane.Y
		local Position, SurfaceNormal = Cast(Guess + Normal * PROBE, -Normal * PROBE * 2)
		if not Position or not SurfaceNormal or SurfaceNormal:Dot(Normal) < MIN_FACING then
			return nil, nil
		end
		return Position + SurfaceNormal * Lift, SurfaceNormal
	end

	local CraterColors = {} :: { number } -- by ring, centre first
	for Ring = 0, CRATER_RINGS do
		table.insert(CraterColors, Mesh:AddColor(Settings.Core:Lerp(Settings.Rim, (Ring / CRATER_RINGS) ^ CRATER_SHADE), 1))
	end
	local Fade = {} :: { number } -- crack colour from root (1) to tip (#Fade)
	for Index = 0, FADE_STEPS do
		table.insert(Fade, Mesh:AddColor(Settings.Color:Lerp(Surface, TIP_BLEND * Index / FADE_STEPS), 1))
	end
	local Crater = math.clamp(Radius * Settings.CraterShare, Settings.Crater[1], Settings.Crater[2])

	-- Cracks first, so the crater (lifted higher) covers where they start.
	local Rays = math.random(Settings.Rays[1], Settings.Rays[2])
	for Index = 1, Rays do
		local Angle = (Index + math.random() * 0.7 - 0.35) / Rays * math.pi * 2
		local Length = Radius * MathUtils.RandomRange({ 0.55, 1 })
		local Start = Vector2.new(math.cos(Angle), math.sin(Angle)) * Crater * 0.5
		for _, Path in CrackMesh._Paths(Start, Angle, Length, Settings.Width, 0, Settings) do
			local Nodes = {} :: { Node }
			for Step, Plane in Path.Points do
				local Position, SurfaceNormal = Project(Plane, LIFT)
				if not Position or not SurfaceNormal then
					break
				end
				local Node = { Plane = Plane, Position = Position, Normal = SurfaceNormal, Along = (Step - 1) / (#Path.Points - 1) }
				if #Nodes > 0 then
					CrackMesh._Split(Nodes, Nodes[#Nodes], Node, Project, 0)
				end
				table.insert(Nodes, Node)
			end
			CrackMesh._Strip(Builder, Nodes, Path.Width, Fade)
		end
	end
	CrackMesh._Crater(Builder, Crater, Project, CraterColors)

	if #Builder.Faces == 0 then
		Mesh:Destroy()
		return nil
	end
	return CrackMesh._Finish(Builder)
end

--- A crack and its forks: each one wanders a bit every step.
function CrackMesh._Paths(
	Start: Vector2,
	Angle: number,
	Length: number,
	Width: number,
	Depth: number,
	Settings: Settings
): { { Points: Path, Width: number } }
	local Points = { Start }
	local Paths = { { Points = Points, Width = Width } }
	local At, Heading, Walked = Start, Angle, 0
	while Walked < Length do
		local Step = Settings.Step * MathUtils.RandomRange({ 0.6, 1.4 })
		Heading += MathUtils.RandomRange({ -Settings.Wiggle, Settings.Wiggle })
		At += Vector2.new(math.cos(Heading), math.sin(Heading)) * Step
		Walked += Step
		table.insert(Points, At)
		local Left = Length - Walked
		if Depth < MAX_DEPTH and #Points > 2 and Left > Settings.Step * 2 and math.random() < Settings.Branch then
			local Side = if math.random() < 0.5 then -1 else 1
			local Fork = Heading + Side * MathUtils.RandomRange({ 0.45, 1 })
			local ForkWidth = Width * (1 - Walked / Length) * 0.7
			for _, Path in CrackMesh._Paths(At, Fork, Left * MathUtils.RandomRange({ 0.35, 0.7 }), ForkWidth, Depth + 1, Settings) do
				table.insert(Paths, Path)
			end
		end
	end
	return Paths
end

--- Adds points in between where a straight segment would cut through a corner.
function CrackMesh._Split(Nodes: { Node }, A: Node, B: Node, Project: Project, Depth: number)
	if Depth >= MAX_SPLITS then
		return
	end
	local Plane = (A.Plane + B.Plane) / 2
	local Position, Normal = Project(Plane, LIFT)
	if not Position or not Normal or (Position - (A.Position + B.Position) / 2).Magnitude < SPLIT_GAP then
		return
	end
	local Middle = { Plane = Plane, Position = Position, Normal = Normal, Along = (A.Along + B.Along) / 2 }
	CrackMesh._Split(Nodes, A, Middle, Project, Depth + 1)
	table.insert(Nodes, Middle)
	CrackMesh._Split(Nodes, Middle, B, Project, Depth + 1)
end

--- A ribbon that gets thinner and lighter toward the tip.
function CrackMesh._Strip(Builder: Builder, Nodes: { Node }, Width: number, Fade: { number })
	if #Nodes < 2 then
		return
	end
	local Lefts, Rights, Colors = {}, {}, {}
	for Index, Node in Nodes do
		Colors[Index] = Fade[1 + math.floor(Node.Along * (#Fade - 1) + 0.5)]
		local Half = Width * (1 - Node.Along) ^ 0.8 / 2
		local Before = Nodes[math.max(Index - 1, 1)].Position
		local After = Nodes[math.min(Index + 1, #Nodes)].Position
		local Across = (After - Before):Cross(Node.Normal)
		Across = if Across.Magnitude > 1e-4 then Across.Unit else Vector3.zero
		Lefts[Index] = CrackMesh._Vertex(Builder, Node.Position + Across * Half)
		Rights[Index] = CrackMesh._Vertex(Builder, Node.Position - Across * Half)
	end
	for Index = 1, #Nodes - 1 do
		local Near, Far = Colors[Index], Colors[Index + 1]
		local Normal = Nodes[Index].Normal
		CrackMesh._Face(Builder, Lefts[Index], Rights[Index], Lefts[Index + 1], Normal, Near, Near, Far)
		CrackMesh._Face(Builder, Rights[Index], Rights[Index + 1], Lefts[Index + 1], Normal, Near, Far, Far)
	end
end

--- The chipped hole at the hit.
function CrackMesh._Crater(Builder: Builder, Radius: number, Project: Project, Colors: { number })
	local Center, Normal = Project(Vector2.zero, CRATER_LIFT)
	if not Center or not Normal then
		return
	end
	local Middle = CrackMesh._Vertex(Builder, Center)
	local Spokes = {} :: { { number } } -- vertex ids, ring 1 to CRATER_RINGS
	for Index = 1, CRATER_SIDES do
		local Angle = (Index + math.random() * 0.6 - 0.3) / CRATER_SIDES * math.pi * 2
		local Out = Vector2.new(math.cos(Angle), math.sin(Angle)) * Radius * MathUtils.RandomRange({ 0.55, 1.2 })
		local Spoke = {}
		for Ring = 1, CRATER_RINGS do
			local Position = Project(Out * Ring / CRATER_RINGS, CRATER_LIFT)
			if not Position then
				break
			end
			table.insert(Spoke, CrackMesh._Vertex(Builder, Position))
		end
		if #Spoke == CRATER_RINGS then
			table.insert(Spokes, Spoke)
		end
	end
	for Index, Spoke in Spokes do
		local Next = Spokes[Index % #Spokes + 1]
		CrackMesh._Face(Builder, Middle, Spoke[1], Next[1], Normal, Colors[1], Colors[2], Colors[2])
		for Ring = 1, CRATER_RINGS - 1 do
			local Inner, Outer = Colors[Ring + 1], Colors[Ring + 2]
			CrackMesh._Face(Builder, Spoke[Ring], Spoke[Ring + 1], Next[Ring + 1], Normal, Inner, Outer, Outer)
			CrackMesh._Face(Builder, Spoke[Ring], Next[Ring + 1], Next[Ring], Normal, Inner, Outer, Inner)
		end
	end
end

function CrackMesh._Vertex(Builder: Builder, World: Vector3): number
	local Local = Builder.Frame:PointToObjectSpace(World)
	local Id = Builder.Mesh:AddVertex(Local)
	Builder.Positions[Id] = Local
	return Id
end

--- Queues a triangle turned to face Normal (world), with a colour id per corner.
function CrackMesh._Face(
	Builder: Builder,
	A: number,
	B: number,
	C: number,
	Normal: Vector3,
	ColorA: number,
	ColorB: number,
	ColorC: number
)
	local PA, PB, PC = Builder.Positions[A], Builder.Positions[B], Builder.Positions[C]
	local Facing = (PB - PA):Cross(PC - PA)
	if Facing.Magnitude < 1e-8 then
		return
	end
	if Facing:Dot(Builder.Frame:VectorToObjectSpace(Normal)) < 0 then
		A, B, ColorA, ColorB = B, A, ColorB, ColorA
	end
	table.insert(Builder.Faces, { A, B, C, ColorA, ColorB, ColorC })
end

--- Centres the mesh (a MeshPart sits at the middle of its mesh) and makes the part.
function CrackMesh._Finish(Builder: Builder): Crack?
	local Mesh = Builder.Mesh
	for _, Face in Builder.Faces do
		local Id = Mesh:AddTriangle(Face[1], Face[2], Face[3])
		Mesh:SetFaceColors(Id, { Face[4], Face[5], Face[6] })
	end
	local Min, Max = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, Local in Builder.Positions do
		Min, Max = Min:Min(Local), Max:Max(Local)
	end
	local Center = (Min + Max) / 2
	for Id, Local in Builder.Positions do
		Mesh:SetPosition(Id, Local - Center)
	end
	local Made, Part = pcall(AssetService.CreateMeshPartAsync, AssetService, Content.fromObject(Mesh), {
		CollisionFidelity = Enum.CollisionFidelity.Box,
	})
	if not Made then
		Log.warn(`[CrackMesh] can't make the crack: {Part}`)
		Mesh:Destroy()
		return nil
	end
	Part.Name = "Crack"
	Part.Anchored = true
	Part.CanCollide = false
	Part.CanQuery = false
	Part.CanTouch = false
	Part.CastShadow = false
	Part.Material = Enum.Material.SmoothPlastic
	Part.Color = Color3.new(1, 1, 1) -- the vertex colours carry the look
	Part.CFrame = Builder.Frame * CFrame.new(Center)
	return { Part = Part, Mesh = Mesh }
end

return CrackMesh
