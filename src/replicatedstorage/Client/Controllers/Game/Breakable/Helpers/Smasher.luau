--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Definitions = Shared:WaitForChild("Definitions"):WaitForChild("Game")
local BreakableConfig = require(Definitions:WaitForChild("Breakable"):WaitForChild("BreakableConfig"))
local BreakableModel = require(Shared:WaitForChild("Game"):WaitForChild("Breakable"):WaitForChild("BreakableModel"))
local Debris = require(script.Parent.Debris)
local Structure = require(script.Parent.Structure)

-- TYPES
export type Smash = {
	Hit: Structure.Piece, -- what was hit; always breaks
	Point: Vector3,
	Velocity: Vector3,
	Impact: number,
	Radius: number,
	Center: Vector3, -- of what hit it
	PassThrough: Debris.PassThrough?,
}

-- CONSTANTS
local FALLOFF_MIN = 0.3 -- push share at the edge of the break radius
local SHARD_DRIFT = 0.04 -- push share of glass shards outside the radius (they mostly just drop)

local Smasher = {}
Smasher.__index = Smasher

--- Overlap: what a smash can reach.
function Smasher.new(Pieces: any, Loose: any, Overlap: OverlapParams)
	local self = setmetatable({}, Smasher)
	self.Structure = Pieces
	self.Debris = Loose
	self.Overlap = Overlap
	return self
end

--- Breaks everything around the hit, then drops what's left hanging.
function Smasher:Smash(Smash: Smash)
	local Touched = {} :: { Structure.Piece } -- intact pieces that may have lost their support
	for Piece in self:_FindInReach(Smash) do
		if #Piece.Parts == 1 and BreakableModel.CanShatter(Piece.Root, BreakableConfig.Types[Piece.Type]) then
			self:_Shatter(Smash, Piece, Touched)
		else
			self:_Break(Smash, Piece, Touched)
		end
	end
	self:_DropUnsupported(Smash, Touched)
end

--- The pieces this smash is hard enough to break.
function Smasher:_FindInReach(Smash: Smash): { [Structure.Piece]: boolean }
	local Found = { [Smash.Hit] = true }
	for _, Part in workspace:GetPartBoundsInRadius(Smash.Point, Smash.Radius, self.Overlap) do
		local Piece = self.Structure:Get(Part)
		local TypeConfig = Piece and BreakableConfig.Types[Piece.Type]
		if TypeConfig and not TypeConfig.Dent and Smash.Impact >= TypeConfig.BreakSpeed then
			Found[Piece] = true
		end
	end
	return Found
end

--- Glass: the whole pane goes, shards near the hit fly and the rest drop.
function Smasher:_Shatter(Smash: Smash, Piece: Structure.Piece, Touched: { Structure.Piece })
	local TypeConfig = BreakableConfig.Types[Piece.Type]
	local Shards, Former = self.Structure:Shatter(Piece, Smash.Point, TypeConfig)
	table.move(Former, 1, #Former, #Touched + 1, Touched)
	for _, Shard in Shards do
		local Distance = (Shard.Position - Smash.Point).Magnitude
		local Near = Distance <= Smash.Radius
		local Falloff = if Near then Smasher._Falloff(Distance, Smash.Radius) else SHARD_DRIFT
		self:_Free(Shard, { Shard }, TypeConfig, Smash, Falloff, Near)
	end
end

--- Splits Piece if it can, frees what's near the hit and keeps the rest standing.
function Smasher:_Break(Smash: Smash, Piece: Structure.Piece, Touched: { Structure.Piece })
	local TypeConfig = BreakableConfig.Types[Piece.Type]
	local Pieces = self.Structure
	local Parts, Former = { Piece }, {}
	if #Piece.Parts == 1 and BreakableModel.CanSplit(Piece.Root, TypeConfig) then
		Parts, Former = Pieces:Split(Piece, Smash.Point, Smash.Radius, Smash.Impact, TypeConfig)
		table.move(Former, 1, #Former, #Touched + 1, Touched)
	end
	local Kept = {}
	for _, Chunk in Parts do
		local Distance = (Chunk.Root.Position - Smash.Point).Magnitude
		if Distance > Smash.Radius and Chunk ~= Smash.Hit then
			table.insert(Kept, Chunk)
			continue
		end
		local Neighbors = Pieces:Release(Chunk)
		table.move(Neighbors, 1, #Neighbors, #Touched + 1, Touched)
		self:_Free(Chunk.Root, Chunk.Parts, TypeConfig, Smash, Smasher._Falloff(Distance, Smash.Radius), true)
	end
	if Parts[1] ~= Piece then
		-- link the new chunks only now: the freed ones are out of the queries
		Pieces:LinkPieces(Kept)
		table.move(Kept, 1, #Kept, #Touched + 1, Touched)
	end
end

function Smasher:_DropUnsupported(Smash: Smash, Touched: { Structure.Piece })
	for _, Piece in self.Structure:FindUnsupported(Touched) do
		local TypeConfig = BreakableConfig.Types[Piece.Type]
		if not TypeConfig.Dent then -- those never come loose
			self.Structure:Release(Piece)
			self:_Free(Piece.Root, Piece.Parts, TypeConfig, Smash, 0, false)
		end
	end
end

--- Throws a piece loose. Near = inside the smash's radius.
function Smasher:_Free(Root: BasePart, Parts: { BasePart }, TypeConfig, Smash: Smash, Falloff: number, Near: boolean)
	local Side = if Near then Debris.Side(Root.Position, Smash.Center, Smash.Velocity) else nil
	local Linear, Angular = Debris.Launch(Smash.Velocity, Smash.Impact, TypeConfig, Falloff, Side)
	local PassThrough = if Near and not TypeConfig.Solid then Smash.PassThrough else nil
	self.Debris:Free(Root, Parts, TypeConfig, Linear, Angular, PassThrough)
end

--- Push share for a piece Distance from the hit: 1 at the hit, FALLOFF_MIN at the edge.
function Smasher._Falloff(Distance: number, Radius: number): number
	return 1 - (1 - FALLOFF_MIN) * math.clamp(Distance / math.max(Radius, 1e-3), 0, 1)
end

return Smasher
