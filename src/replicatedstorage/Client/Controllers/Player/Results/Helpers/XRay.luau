--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local Janitor = require(Packages:WaitForChild("Janitor"))
local Ripple = require(Packages:WaitForChild("Ripple")) :: any

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Definitions = Shared:WaitForChild("Definitions"):WaitForChild("Player")
local ResultsConfig = require(Definitions:WaitForChild("Results"):WaitForChild("ResultsConfig"))
local XRayShapes = require(Definitions:WaitForChild("Results"):WaitForChild("XRayShapes"))
local SoundUtils = require(Shared:WaitForChild("Utils"):WaitForChild("Instances"):WaitForChild("SoundUtils"))

-- TYPES
type Piece = {
	Part: BasePart,
	Offset: CFrame, -- the mesh in its body part's space
	Pivot: Vector3, -- where it breaks / bends, in the body part's space
	Axis: Vector3, -- local axis it moves along when broken
	Tilt: Vector3, -- local axis it bends around
	Side: number, -- -1 / 1 which way
	Whole: boolean, -- doesn't split: pops out from the part's centre instead
}
type Bone = { Id: string, Pieces: { Piece }, Broken: number, Snap: any? }
type Body = { Part: BasePart, Shell: BasePart, Bones: { Bone } }

-- CONSTANTS
local STEP_NAME = "ResultsXRay"
local AXES = { X = Vector3.xAxis, Y = Vector3.yAxis, Z = Vector3.zAxis }
local TILTS = { X = Vector3.zAxis, Y = Vector3.zAxis, Z = Vector3.xAxis }
local MESH_TURN = CFrame.Angles(0, math.pi, 0) -- the importer turns GLB meshes around (glTF front is +Z)

local XRay = {}
XRay.__index = XRay

function XRay.new(Character: Model)
	local self = setmetatable({}, XRay)
	self.Character = Character
	self.Janitor = Janitor.new()
	self.Active = false
	self.Bodies = {} :: { Body }
	self.LastSound = -math.huge
	self.LastFade = -1
	self.Hidden = {} :: { { Instance: Instance, Saved: number } } -- the real body, faded out
	return self
end

--- Starts the X-ray. Broken = times each bone broke, per body part name (BonesController:GetBroken).
function XRay:Show(Broken: { [string]: { [string]: number } })
	if self.Active then
		return
	end
	self.Active = true
	self.LastFade = -1
	local Config = ResultsConfig.XRay
	local Folder = self.Janitor:Add(Instance.new("Model"))
	Folder.Name = "ResultsXRay"
	local Ghost = Instance.new("Model")
	Ghost.Name = "Ghost"
	Ghost.Parent = Folder
	self.Ghost = Ghost
	self.Meshes = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("XRayBones")
	self.BonesFolder = Instance.new("Folder")
	self.BonesFolder.Name = "Bones"
	self.BonesFolder.Parent = Folder

	-- only one Highlight, two fight over draw order
	local Outline = Instance.new("Highlight")
	Outline.DepthMode = Enum.HighlightDepthMode.Occluded
	Outline.FillTransparency = 1
	Outline.OutlineColor = Config.Shell
	Outline.OutlineTransparency = 1
	Outline.Parent = Ghost
	self.Outline = Outline

	for _, Child in self.Character:GetChildren() do
		local Shapes = XRayShapes[Child.Name]
		if Shapes and Child:IsA("BasePart") then
			table.insert(self.Bodies, self:_Build(Child, Shapes, Broken[Child.Name] or {}))
		end
	end
	Folder.Parent = workspace.CurrentCamera
	self:_ListHidden()

	self.Fade = Ripple.createMotion(0)
	self.Janitor:Add(function()
		self.Fade:destroy()
	end)
	self.Janitor:Add(task.delay(ResultsConfig.Timeline.XRay, function()
		self.Fade:spring(1, Config.FadeSpring)
	end))
	self:_ScheduleSnaps()

	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value + 3, function(DeltaTime)
		self:_Step(DeltaTime)
	end)
	self.Janitor:Add(function()
		RunService:UnbindFromRenderStep(STEP_NAME)
	end)
end

function XRay:Hide()
	if not self.Active then
		return
	end
	self.Active = false
	for _, Entry in self.Hidden do
		(Entry.Instance :: any).LocalTransparencyModifier = Entry.Saved
	end
	table.clear(self.Hidden)
	for _, Body in self.Bodies do
		for _, Bone in Body.Bones do
			if Bone.Snap then
				Bone.Snap:destroy()
			end
		end
	end
	table.clear(self.Bodies)
	self.Janitor:Cleanup()
end

--- The see-through copy of a body part and the bones inside it.
function XRay:_Build(Part: BasePart, Shapes: { XRayShapes.Shape }, Broken: { [string]: number }): Body
	local Config = ResultsConfig.XRay
	local Archivable = Part.Archivable
	Part.Archivable = true -- a player's character parts may not clone otherwise
	local Shell = Part:Clone()
	Part.Archivable = Archivable
	Shell:ClearAllChildren()
	XRay._MakeVisual(Shell)
	Shell.Material = Enum.Material.SmoothPlastic
	Shell.Color = Config.Shell
	Shell.Parent = self.Ghost

	local Body: Body = { Part = Part, Shell = Shell, Bones = {} }
	local ById = {} :: { [string]: Bone }
	for _, Shape in Shapes do
		local Template = self.Meshes:FindFirstChild(Shape.Mesh)
		if not Template then
			continue
		end
		local Bone = ById[Shape.Bone]
		if not Bone then
			Bone = { Id = Shape.Bone, Pieces = {}, Broken = Broken[Shape.Bone] or 0 }
			ById[Shape.Bone] = Bone
			table.insert(Body.Bones, Bone)
		end
		local Mesh = Template:Clone() :: BasePart
		Mesh.Size = Part.Size * Shape.Size
		Mesh.Color = Config.Bone
		XRay._MakeVisual(Mesh)
		Mesh.Parent = self.BonesFolder
		local Centre = Part.Size * Shape.Offset
		table.insert((Bone :: Bone).Pieces, XRay._Piece(Mesh, Shape, Centre, Part.Size))
	end
	return Body
end

--- Long bones split in two, small ones pop out.
function XRay._Piece(Mesh: BasePart, Shape: XRayShapes.Shape, Centre: Vector3, PartSize: Vector3): Piece
	local Piece: Piece = {
		Part = Mesh,
		Offset = CFrame.new(Centre) * MESH_TURN,
		Pivot = Centre,
		Axis = Vector3.zero,
		Tilt = Vector3.zAxis,
		Side = 1,
		Whole = Shape.Split == nil,
	}
	if Shape.Split then
		Piece.Pivot = PartSize * (Shape.Pivot or Vector3.zero)
		Piece.Axis = AXES[Shape.Split]
		Piece.Tilt = TILTS[Shape.Split]
		Piece.Side = Shape.Side or 1
	elseif Centre.Magnitude > 1e-3 then
		Piece.Axis = Centre.Unit
		local Across = Centre.Unit:Cross(Vector3.yAxis)
		Piece.Tilt = if Across.Magnitude > 1e-3 then Across.Unit else Vector3.xAxis
	end
	return Piece
end

--- Anchored, invisible to physics and queries, starts hidden.
function XRay._MakeVisual(Part: BasePart)
	Part.Anchored = true
	Part.CanCollide = false
	Part.CanQuery = false
	Part.CanTouch = false
	Part.CastShadow = false
	Part.Massless = true
	Part.Transparency = 1
end

--- Broken bones snap one after another, the most broken last, spread over Timeline.BonesTime.
function XRay:_ScheduleSnaps()
	local Order = {} :: { { Bone: Bone, Body: Body } }
	for _, Body in self.Bodies do
		for _, Bone in Body.Bones do
			if Bone.Broken > 0 then
				table.insert(Order, { Bone = Bone, Body = Body })
			end
		end
	end
	table.sort(Order, function(A, B)
		return A.Bone.Broken < B.Bone.Broken
	end)
	local Timeline = ResultsConfig.Timeline
	for Index, Entry in Order do
		local At = Timeline.Bones + Timeline.BonesTime * (Index - 1) / #Order
		self.Janitor:Add(task.delay(At, function()
			self:_Snap(Entry.Bone, Entry.Body)
		end))
	end
end

function XRay:_Snap(Bone: Bone, Body: Body)
	for _, Piece in Bone.Pieces do
		Piece.Part.Color = ResultsConfig.XRay.Broken
	end
	Bone.Snap = Ripple.createMotion(0)
	Bone.Snap:spring(1, ResultsConfig.XRay.SnapSpring)
	if os.clock() - self.LastSound >= ResultsConfig.XRay.SoundGap then
		self.LastSound = os.clock()
		SoundUtils.PlayRandom(SoundUtils.GetAll("Bones", "Crack"), Body.Part, ResultsConfig.XRay.SnapVolume)
	end
end

function XRay:_Step(DeltaTime: number)
	local Config = ResultsConfig.XRay
	local Fade: number = self.Fade:step(DeltaTime)
	for _, Entry in self.Hidden do
		(Entry.Instance :: any).LocalTransparencyModifier = Fade -- every frame: the camera scripts write it too
	end
	self.Outline.OutlineTransparency = 1 - Fade * (1 - Config.ShellOutline)

	local Fading = Fade ~= self.LastFade -- transparency writes only while it fades (104 meshes)
	self.LastFade = Fade
	local Parts, CFrames = {}, {}
	for _, Body in self.Bodies do
		if Fading then
			Body.Shell.Transparency = 1 - Fade * (1 - Config.ShellTransparency)
		end
		table.insert(Parts, Body.Shell)
		table.insert(CFrames, Body.Part.CFrame)
		for _, Bone in Body.Bones do
			local Snap: number = if Bone.Snap then Bone.Snap:step(DeltaTime) else 0
			for _, Piece in Bone.Pieces do
				local Placed
				if Snap == 0 then
					Placed = Body.Part.CFrame * Piece.Offset
				else
					local Gap = if Piece.Whole then Config.PopGap else Config.SnapGap / 2
					local Angle = if Piece.Whole then Config.PopTilt else Config.SnapTilt
					local Bend = CFrame.new(Piece.Pivot + Piece.Axis * Piece.Side * Gap * Snap)
						* CFrame.fromAxisAngle(Piece.Tilt, math.rad(Piece.Side * Angle * Snap))
						* CFrame.new(-Piece.Pivot)
					Placed = Body.Part.CFrame * Bend * Piece.Offset
				end
				if Fading then
					Piece.Part.Transparency = 1 - Fade
				end
				table.insert(Parts, Piece.Part)
				table.insert(CFrames, Placed)
			end
		end
	end
	workspace:BulkMoveTo(Parts, CFrames, Enum.BulkMoveMode.FireCFrameChanged)
end

--- The real body's parts, accessories and face: they fade out as the ghost fades in.
function XRay:_ListHidden()
	for _, Child in self.Character:GetDescendants() do
		if Child:IsA("BasePart") or Child:IsA("Decal") then
			table.insert(self.Hidden, { Instance = Child, Saved = (Child :: any).LocalTransparencyModifier })
		end
	end
end

function XRay:Destroy()
	self:Hide()
	self.Janitor:Destroy()
end

return XRay
