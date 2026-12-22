--!strict

-- SERVICES
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Janitor"))

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GeometryUtils = require(Shared:WaitForChild("Utils"):WaitForChild("Math"):WaitForChild("GeometryUtils"))
local Log = require(Shared:WaitForChild("Core"):WaitForChild("Logging"):WaitForChild("Log"))

-- TYPES
export type Settings = {
	Wrinkle: number, -- buckling, share of the crush
	WrinkleSize: number, -- studs between folds
	MaxTotal: number, -- studs a point can end up from where it was built
}
type Entry = {
	Mesh: EditableMesh,
	Original: { [number]: Vector3 }, -- vertex id -> where it was built, once it has moved
}
type Pending = { Contact: Vector3, Back: Vector3, Depth: number, Zone: number, Width: number } -- part space

-- Needs "Allow Mesh / Image APIs" enabled in the experience settings.
local MeshDents = {}
MeshDents.__index = MeshDents

function MeshDents.new(Parts: { MeshPart }, Settings: Settings)
	local self = setmetatable({}, MeshDents)
	self.Janitor = Janitor.new()
	self.Settings = Settings
	self.Parts = Parts
	self.Entries = {} :: { [MeshPart]: Entry }
	self.Pending = {} :: { [MeshPart]: { Pending } }
	self.Destroyed = false
	self.Seed = Vector3.new(math.random(), math.random(), math.random()) * 100 -- each set folds its own way
	self.Janitor:Add(task.spawn(function()
		for _, Part in Parts do
			self:_Load(Part)
		end
	end))
	return self
end

--- Dents the meshes at Point, deepest there and fading out around it.
function MeshDents:Crush(Point: Vector3, Push: Vector3, Depth: number, Zone: number, Width: number)
	local Reach = math.sqrt(Zone * Zone + Width * Width)
	for _, Part in self.Parts do
		if Part.Transparency >= 1 or not Part.Parent then
			continue
		end
		local Contact = Part.CFrame:PointToObjectSpace(Point) -- part space, studs
		if GeometryUtils.DistanceToBox(Contact, Vector3.zero, Part.Size) >= Reach then
			continue
		end
		local Hit = { Contact = Contact, Back = Part.CFrame:VectorToObjectSpace(Push), Depth = Depth, Zone = Zone, Width = Width }
		local Entry = self.Entries[Part]
		if Entry then
			self:_CrushPart(Part, Entry, Hit)
		else
			local List = self.Pending[Part] or {}
			table.insert(List, Hit)
			self.Pending[Part] = List
		end
	end
end

function MeshDents:_CrushPart(Part: MeshPart, Entry: Entry, Hit: Pending)
	local Settings = self.Settings
	local Zone, Width = Hit.Zone, Hit.Width
	local Scale = Part.Size / Part.MeshSize
	local Contact, Back = Hit.Contact, Hit.Back
	local Mesh = Entry.Mesh
	local Reach = math.sqrt(Zone * Zone + Width * Width)
	local Ids = Mesh:FindVerticesWithinSphere(Contact / Scale, Reach / math.min(Scale.X, Scale.Y, Scale.Z))
	if #Ids == 0 then
		return
	end
	local Positions = Mesh:BatchGetValues(Ids)
	local Moved = table.create(#Ids)
	for Index, Id in Ids do
		local Position = Positions[Index] :: Vector3
		local Original = Entry.Original[Id] or Position
		Entry.Original[Id] = Original
		local Offset = Position * Scale - Contact
		local Behind = Offset:Dot(Back)
		local Side = (Offset - Back * Behind).Magnitude
		Behind = math.max(Behind, 0) -- anything sticking out past the contact crushes fully
		if Behind >= Zone or Side >= Width then
			Moved[Index] = Position
			continue
		end
		local Across = Side / Width
		local Amount = Hit.Depth * (1 - Behind / Zone) * (1 - Across * Across) ^ 2
		local Fold = MeshDents._Fold(Original * Scale / Settings.WrinkleSize + self.Seed) * Settings.Wrinkle
		local Total = Position * Scale + (Back + Fold) * Amount - Original * Scale
		if Total.Magnitude > Settings.MaxTotal then
			Total = Total.Unit * Settings.MaxTotal
		end
		Moved[Index] = Original + Total / Scale
	end
	Mesh:BatchSetValues(Ids, Moved)
	MeshDents._ResetNormals(Mesh, Ids)
end

--- Same point, same noise, so the mesh doesn't tear.
function MeshDents._Fold(At: Vector3): Vector3
	return Vector3.new(
		math.noise(At.X, At.Y, At.Z),
		math.noise(At.Y + 31.4, At.Z, At.X),
		math.noise(At.Z - 17.7, At.X, At.Y)
	) * 2
end

--- Normals of the faces around Ids go back to automatic, following the new shape.
function MeshDents._ResetNormals(Mesh: EditableMesh, Ids: { number })
	local Seen = {} :: { [number]: boolean }
	local Normals = {}
	for _, List in Mesh:BatchGetVertexAttributes(Enum.MeshAttribute.Normal, Ids) do
		for _, Normal in List do
			if not Seen[Normal] then
				Seen[Normal] = true
				table.insert(Normals, Normal)
			end
		end
	end
	if #Normals > 0 then
		Mesh:BatchSetValues(Normals, nil :: any)
	end
end

function MeshDents:_Load(Part: MeshPart)
	local Loaded, Mesh = pcall(AssetService.CreateEditableMeshAsync, AssetService, Part.MeshContent)
	if not Loaded or not Mesh then
		Log.warn(`[MeshDents] can't edit {Part:GetFullName()}'s mesh: {Mesh}`)
		return
	end
	local Made, Applied = pcall(AssetService.CreateMeshPartAsync, AssetService, Content.fromObject(Mesh), {
		CollisionFidelity = Enum.CollisionFidelity.Box, -- dented meshes are visuals: a loose copy is a box
	})
	if not Made or self.Destroyed or not Part.Parent then
		Mesh:Destroy()
		if Made then
			Applied:Destroy()
		else
			Log.warn(`[MeshDents] can't apply {Part:GetFullName()}'s mesh: {Applied}`)
		end
		return
	end
	Part:ApplyMesh(Applied)
	Applied:Destroy()
	self.Janitor:Add(Mesh)
	local Entry = { Mesh = Mesh, Original = {} }
	self.Entries[Part] = Entry
	for _, Hit in self.Pending[Part] or {} do
		self:_CrushPart(Part, Entry, Hit)
	end
	self.Pending[Part] = nil
end

function MeshDents:Destroy()
	self.Destroyed = true
	table.clear(self.Entries)
	table.clear(self.Pending)
	self.Janitor:Destroy()
end

return MeshDents
