--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Utils = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils")
local GeometryUtils = require(Utils:WaitForChild("Math"):WaitForChild("GeometryUtils"))
local PartPool = require(Utils:WaitForChild("Instances"):WaitForChild("PartPool"))

-- TYPES
type Box = { Center: Vector3, Size: Vector3 }

-- CONSTANTS
local CUT = { 0.35, 0.65 } -- where along the side a box is cut

local Fracture = {}

--- Chunk parts replacing Part (Part released to the pool), or { Part } when nothing was cut.
function Fracture.Split(Part: BasePart, Hit: Vector3, Radius: number, Chunk: { number }, MaxChunks: number): { BasePart }
	local HitLocal = Part.CFrame:PointToObjectSpace(Hit)
	local Done = {} :: { Box }
	local Queue = { { Center = Vector3.zero, Size = Part.Size } } :: { Box }
	local Head = 1
	while Head <= #Queue do
		local Box = Queue[Head]
		Head += 1
		local Total = #Done + (#Queue - Head + 1) + 1 -- boxes once this one is placed
		local Distance = GeometryUtils.DistanceToBox(HitLocal, Box.Center, Box.Size)
		local Target = Chunk[1] + (Chunk[2] - Chunk[1]) * math.clamp(Distance / math.max(Radius, 1e-3), 0, 1)
		local Axis = Fracture._LongestAxis(Box.Size)
		local Length = Box.Size:Dot(Axis)
		if Distance >= Radius or Length <= Target or Total + 1 > MaxChunks then
			table.insert(Done, Box)
			continue
		end
		local Cut = CUT[1] + math.random() * (CUT[2] - CUT[1])
		local Start = Box.Center - Axis * (Length / 2)
		table.insert(Queue, { Center = Start + Axis * (Length * Cut / 2), Size = Box.Size - Axis * (Length * (1 - Cut)) })
		table.insert(Queue, { Center = Start + Axis * (Length * (1 + Cut) / 2), Size = Box.Size - Axis * (Length * Cut) })
	end
	if #Done <= 1 then
		return { Part }
	end

	local Chunks = {}
	for _, Box in Done do
		local NewChunk = PartPool.Get("Part", Part)
		NewChunk.Size = Box.Size
		NewChunk.CFrame = Part.CFrame * CFrame.new(Box.Center)
		table.insert(Chunks, NewChunk)
	end
	PartPool.Release(Part)
	return Chunks
end

function Fracture._LongestAxis(Size: Vector3): Vector3
	if Size.X >= Size.Y and Size.X >= Size.Z then
		return Vector3.xAxis
	end
	return if Size.Y >= Size.Z then Vector3.yAxis else Vector3.zAxis
end

return Fracture
