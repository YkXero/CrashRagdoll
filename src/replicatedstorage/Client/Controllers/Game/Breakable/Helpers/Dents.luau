--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local MeshDents = require(Shared:WaitForChild("Utils"):WaitForChild("Instances"):WaitForChild("MeshDents"))
local Structure = require(script.Parent.Structure)

-- TYPES
type State = { Mesh: any, Shift: Vector3, Last: number }

-- For breakables that never break (containers): they crumple and slide a little.
local Dents = {}
Dents.__index = Dents

function Dents.new()
	local self = setmetatable({}, Dents)
	self.States = {} :: { [Structure.Piece]: State }
	return self
end

--- Into: the way it's pushed. Settings: the type's Dent config.
function Dents:Hit(Piece: Structure.Piece, Point: Vector3, Into: Vector3, Impact: number, Settings: any)
	local Now = os.clock()
	local State: State? = self.States[Piece]
	if Impact < Settings.MinImpact or (State and Now - State.Last < Settings.Cooldown) then
		return
	end
	local Current: State = State or self:_Track(Piece, Settings)
	Current.Last = Now
	local Depth = math.min(Impact * Settings.DepthPerSpeed, Settings.MaxDepth)
	local Width = math.min(Settings.Width + Impact * Settings.WidthPerSpeed, Settings.MaxWidth)
	Current.Mesh:Crush(Point, Into, Depth, Settings.Zone, Width)
	Dents._Slide(Piece, Current, Into, Impact, Settings)
end

function Dents:_Track(Piece: Structure.Piece, Settings: any): State
	local Meshes = {}
	for _, Part in Piece.Parts do
		if Part:IsA("MeshPart") then
			table.insert(Meshes, Part)
		end
	end
	local State: State = { Mesh = MeshDents.new(Meshes, Settings), Shift = Vector3.zero, Last = 0 }
	self.States[Piece] = State
	return State
end

--- Pushes the piece along the ground, at most MaxShift from where it started.
function Dents._Slide(Piece: Structure.Piece, State: State, Into: Vector3, Impact: number, Settings: any)
	local Flat = Into * Vector3.new(1, 0, 1)
	if Flat.Magnitude < 1e-3 then
		return
	end
	local Shift = State.Shift + Flat.Unit * math.min(Impact * Settings.NudgePerSpeed, Settings.MaxNudge)
	if Shift.Magnitude > Settings.MaxShift then
		Shift = Shift.Unit * Settings.MaxShift
	end
	local Step = Shift - State.Shift
	State.Shift = Shift
	local CFrames = table.create(#Piece.Parts) :: { CFrame }
	for Index, Part in Piece.Parts do
		CFrames[Index] = Part.CFrame + Step
	end
	workspace:BulkMoveTo(Piece.Parts, CFrames, Enum.BulkMoveMode.FireCFrameChanged) -- every part, welds or not
end

function Dents:Destroy()
	for _, State in self.States do
		State.Mesh:Destroy()
	end
	table.clear(self.States)
end

return Dents
