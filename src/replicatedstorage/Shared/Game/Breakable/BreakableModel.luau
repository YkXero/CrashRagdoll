--!strict

-- CONSTANTS
local WELDS = { "Weld", "WeldConstraint", "ManualWeld" }

-- Workspace.Map.Breakables: one Part or Model per prop, anchored, with a Breakable attribute.
local BreakableModel = {}

BreakableModel.Folder = "Breakables" -- under Workspace.Map (edit), ReplicatedStorage.Assets (runtime), Workspace (live, client)
BreakableModel.TypeAttribute = "Breakable" -- on the prop: its BreakableConfig.Types entry
BreakableModel.IdAttribute = "BreakableId" -- on the prop, stamped by the server: how clients and server name it
BreakableModel.GroundedAttribute = "Grounded" -- on each part, stamped by the server: touches the map

export type Piece = {
	Root: BasePart, -- the biggest part: velocity is set on it
	Parts: { BasePart },
}

--- Every BasePart of the prop (itself included).
function BreakableModel.GetParts(Prop: Instance): { BasePart }
	local Parts = {}
	if Prop:IsA("BasePart") then
		table.insert(Parts, Prop)
	end
	for _, Descendant in Prop:GetDescendants() do
		if Descendant:IsA("BasePart") then
			table.insert(Parts, Descendant)
		end
	end
	return Parts
end

--- The prop's pieces: its parts grouped by the welds between them.
function BreakableModel.GetPieces(Prop: Instance): { Piece }
	local Parts = BreakableModel.GetParts(Prop)
	local Leader = {} :: { [BasePart]: BasePart }
	for _, Part in Parts do
		Leader[Part] = Part
	end
	local Find
	Find = function(Part: BasePart): BasePart
		local Top = Leader[Part]
		if Top == Part then
			return Part
		end
		Top = Find(Top)
		Leader[Part] = Top
		return Top
	end

	for _, Descendant in Prop:GetDescendants() do
		if table.find(WELDS, Descendant.ClassName) then
			local Weld = Descendant :: any
			local A, B = Weld.Part0, Weld.Part1
			if A and B and Leader[A] and Leader[B] then
				Leader[Find(A)] = Find(B)
			end
		end
	end

	local ByLeader = {} :: { [BasePart]: Piece }
	local Pieces = {}
	for _, Part in Parts do
		local Top = Find(Part)
		local Piece = ByLeader[Top]
		if not Piece then
			Piece = { Root = Part, Parts = {} }
			ByLeader[Top] = Piece
			table.insert(Pieces, Piece)
		end
		table.insert(Piece.Parts, Part)
		local Size, RootSize = Part.Size, Piece.Root.Size
		if Size.X * Size.Y * Size.Z > RootSize.X * RootSize.Y * RootSize.Z then
			Piece.Root = Part
		end
	end
	return Pieces
end

--- Whether a part of a piece of this type splits into chunks when hit.
function BreakableModel.CanSplit(Part: BasePart, TypeConfig): boolean
	return TypeConfig.Chunk ~= nil and Part:IsA("Part") and Part.Shape == Enum.PartType.Block
end

--- Whether a part of a piece of this type shatters whole when hit (glass panes).
function BreakableModel.CanShatter(Part: BasePart, TypeConfig): boolean
	return TypeConfig.Shatter ~= nil and Part:IsA("Part") and Part.Shape == Enum.PartType.Block
end

--- nil when the prop follows the contract, otherwise what's wrong.
function BreakableModel.Validate(Prop: Instance, Types: { [string]: any }): string?
	if not Prop:IsA("BasePart") and not Prop:IsA("Model") then
		return "not a BasePart or Model"
	end
	local TypeName = Prop:GetAttribute(BreakableModel.TypeAttribute)
	if type(TypeName) ~= "string" or not Types[TypeName] then
		return `attribute {BreakableModel.TypeAttribute} is not a BreakableConfig type ({TypeName})`
	end
	local Parts = BreakableModel.GetParts(Prop)
	if #Parts == 0 then
		return "no parts"
	end
	for _, Part in Parts do
		if not Part.Anchored then
			return `{Part.Name} is not Anchored`
		end
	end
	return nil
end

return BreakableModel
