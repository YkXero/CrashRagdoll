--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Definitions = Shared:WaitForChild("Definitions"):WaitForChild("Game")
local BreakableConfig = require(Definitions:WaitForChild("Breakable"):WaitForChild("BreakableConfig"))
local BreakableModel = require(Shared:WaitForChild("Game"):WaitForChild("Breakable"):WaitForChild("BreakableModel"))
local PartPool = require(Shared:WaitForChild("Utils"):WaitForChild("Instances"):WaitForChild("PartPool"))
local Fracture = require(script.Parent.Fracture)
local Shatter = require(script.Parent.Shatter)

-- TYPES
export type Piece = {
	Root: BasePart,
	Parts: { BasePart },
	Type: string,
	PropId: string,
	Grounded: boolean,
	Neighbors: { [Piece]: boolean },
}

local Structure = {}
Structure.__index = Structure

function Structure.new(Intact: Instance, Pool: Instance)
	local self = setmetatable({}, Structure)
	self.Pieces = {} :: { [BasePart]: Piece } -- every intact part -> its piece
	self.Margin = Vector3.one * BreakableConfig.TouchMargin * 2
	self.PieceOverlap = OverlapParams.new()
	self.PieceOverlap.FilterType = Enum.RaycastFilterType.Include
	self.PieceOverlap.FilterDescendantsInstances = { Intact, Pool }
	self.MapOverlap = OverlapParams.new()
	self.MapOverlap.FilterType = Enum.RaycastFilterType.Include
	local Map = workspace:FindFirstChild("Map")
	self.MapOverlap.FilterDescendantsInstances = if Map then { Map } else {}
	return self
end

--- Adds a prop already parented in the Intact folder. Call Link once every prop is in.
function Structure:AddProp(Prop: Instance)
	local Type = Prop:GetAttribute(BreakableModel.TypeAttribute) :: string
	local PropId = Prop:GetAttribute(BreakableModel.IdAttribute) :: string
	for _, Found in BreakableModel.GetPieces(Prop) do
		local Grounded = false
		for _, Part in Found.Parts do
			Grounded = Grounded or Part:GetAttribute(BreakableModel.GroundedAttribute) == true
		end
		self:_Add(Found.Root, Found.Parts, Type, PropId, Grounded)
	end
end

--- Finds every piece's neighbours.
function Structure:Link()
	local Seen = {} :: { [Piece]: boolean }
	for _, Piece in self.Pieces do
		if not Seen[Piece] then
			Seen[Piece] = true
			self:_Link(Piece)
		end
	end
end

--- Finds the neighbours of new pieces (the chunks of a split that stayed up).
function Structure:LinkPieces(Pieces: { Piece })
	for _, Piece in Pieces do
		self:_Link(Piece)
	end
end

function Structure:Get(Part: Instance): Piece?
	return self.Pieces[Part :: BasePart]
end

--- Returns the new chunks (not linked yet) and the old neighbours.
function Structure:Split(Piece: Piece, Hit: Vector3, Radius: number, Impact: number, TypeConfig): ({ Piece }, { Piece })
	local Range = TypeConfig.MaxChunks
	local FullSpeed = math.max(BreakableConfig.ChunksFullSpeed - TypeConfig.BreakSpeed, 1) -- past BreakSpeed
	local Share = math.clamp((Impact - TypeConfig.BreakSpeed) / FullSpeed, 0, 1)
	local MaxChunks = math.round(Range[1] + (Range[2] - Range[1]) * Share)
	local Chunks = Fracture.Split(Piece.Root, Hit, Radius, TypeConfig.Chunk, MaxChunks)
	if #Chunks == 1 and Chunks[1] == Piece.Root then
		return { Piece }, {}
	end
	local Former = self:Release(Piece)
	local NewPieces = {}
	for _, Chunk in Chunks do
		local Grounded = Piece.Grounded and #workspace:GetPartBoundsInBox(Chunk.CFrame, Chunk.Size + self.Margin, self.MapOverlap) > 0
		table.insert(NewPieces, self:_Add(Chunk, { Chunk }, Piece.Type, Piece.PropId, Grounded))
	end
	return NewPieces, Former
end

--- Returns the shards and the old neighbours.
function Structure:Shatter(Piece: Piece, Hit: Vector3, TypeConfig): ({ BasePart }, { Piece })
	local Former = self:Release(Piece)
	return Shatter.Break(Piece.Root, Hit, TypeConfig.Shatter), Former
end

--- Takes a piece out of the structure (it's coming loose). Returns the pieces that touched it.
function Structure:Release(Piece: Piece): { Piece }
	local Former = {}
	for Neighbor in Piece.Neighbors do
		Neighbor.Neighbors[Piece] = nil
		table.insert(Former, Neighbor)
	end
	table.clear(Piece.Neighbors)
	for _, Part in Piece.Parts do
		self.Pieces[Part] = nil
	end
	return Former
end

--- The intact pieces, among Starts and everything connected to them, that no grounded piece holds up.
function Structure:FindUnsupported(Starts: { Piece }): { Piece }
	local Visited = {} :: { [Piece]: boolean }
	local Falling = {}
	for _, Start in Starts do
		if Visited[Start] or not self.Pieces[Start.Root] then
			continue
		end
		local Group = { Start }
		local Grounded = false
		Visited[Start] = true
		local Head = 1
		while Head <= #Group do
			local Piece = Group[Head]
			Head += 1
			Grounded = Grounded or Piece.Grounded
			for Neighbor in Piece.Neighbors do
				if not Visited[Neighbor] then
					Visited[Neighbor] = true
					table.insert(Group, Neighbor)
				end
			end
		end
		if not Grounded then
			table.move(Group, 1, #Group, #Falling + 1, Falling)
		end
	end
	return Falling
end

function Structure:_Add(Root: BasePart, Parts: { BasePart }, Type: string, PropId: string, Grounded: boolean): Piece
	local Piece: Piece = { Root = Root, Parts = Parts, Type = Type, PropId = PropId, Grounded = Grounded, Neighbors = {} }
	for _, Part in Parts do
		self.Pieces[Part] = Piece
	end
	return Piece
end

function Structure:_Link(Piece: Piece)
	for _, Part in Piece.Parts do
		for _, Hit in workspace:GetPartBoundsInBox(Part.CFrame, Part.Size + self.Margin, self.PieceOverlap) do
			local Other = self.Pieces[Hit]
			if Other and Other ~= Piece then
				Piece.Neighbors[Other] = true
				Other.Neighbors[Piece] = true
			end
		end
	end
end

--- Gives the pooled parts (unbroken chunks) back to the pool; the rest go with the Intact folder.
function Structure:Destroy()
	for Part in self.Pieces do
		if PartPool.IsPooled(Part) then
			PartPool.Release(Part)
		end
	end
	table.clear(self.Pieces)
end

return Structure
