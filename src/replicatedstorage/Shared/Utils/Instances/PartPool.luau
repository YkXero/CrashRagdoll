--!strict

-- SERVICES
local RunService = game:GetService("RunService")

-- TYPES
export type ClassName = "Part" | "WedgePart"

-- CONSTANTS
local PARK = CFrame.new(0, 1e5, 0)
local FOLDER = "PartPool" -- in Workspace

local PartPool = {}
PartPool._Free = { Part = {}, WedgePart = {} } :: { [string]: { BasePart } }
PartPool._Pooled = {} :: { [BasePart]: boolean } -- every part this pool made
PartPool._Parked = {} :: { [BasePart]: boolean } -- the ones free right now
PartPool._Folder = nil :: Folder?
PartPool._Warming = false

--- Set Size and CFrame yourself.
function PartPool.Get(ClassName: ClassName, Template: BasePart?): BasePart
	local Free = PartPool._Free[ClassName]
	local Part = table.remove(Free) or PartPool._Make(ClassName)
	PartPool._Parked[Part] = nil
	Part.Anchored = true
	Part.CanCollide = true
	Part.CanQuery = true
	(Part :: any).CustomPhysicalProperties = nil -- back to the material's own physics
	if Template then
		Part.Material = Template.Material
		Part.MaterialVariant = Template.MaterialVariant
		Part.Color = Template.Color
		Part.Transparency = Template.Transparency
		Part.Reflectance = Template.Reflectance
		Part.CastShadow = Template.CastShadow
		Part.CollisionGroup = Template.CollisionGroup
		if Part:IsA("Part") then
			Part.Shape = if Template:IsA("Part") then Template.Shape else Enum.PartType.Block
		end
	end
	return Part
end

--- Gives a part back (parked for reuse), or destroys it if the pool didn't make it.
function PartPool.Release(Part: BasePart)
	if not PartPool._Pooled[Part] then
		Part:Destroy()
		return
	end
	if PartPool._Parked[Part] then
		return
	end
	PartPool._Parked[Part] = true
	Part.Anchored = true
	Part.CanCollide = false
	Part.CanQuery = false
	Part.CFrame = PARK
	table.insert(PartPool._Free[Part.ClassName], Part)
end

--- The Workspace folder the pooled parts live in (for query filters).
function PartPool.GetFolder(): Folder
	local Existing = PartPool._Folder
	if Existing and Existing.Parent then
		return Existing
	end
	local Folder = Instance.new("Folder")
	Folder.Name = FOLDER
	Folder.Parent = workspace
	PartPool._Folder = Folder
	return Folder
end

function PartPool.IsPooled(Part: BasePart): boolean
	return PartPool._Pooled[Part] == true
end

--- Fills the pool up to Counts ({ Part = 400, WedgePart = 200 }), PerFrame parts each frame.
function PartPool.Prewarm(Counts: { [string]: number }, PerFrame: number)
	if PartPool._Warming then
		return
	end
	PartPool._Warming = true
	task.spawn(function()
		for ClassName, Count in Counts do
			local Free = PartPool._Free[ClassName]
			while #Free < Count do
				for _ = 1, math.min(PerFrame, Count - #Free) do
					local Part = PartPool._Make(ClassName :: ClassName)
					PartPool._Parked[Part] = true
					table.insert(Free, Part)
				end
				RunService.Heartbeat:Wait()
			end
		end
		PartPool._Warming = false
	end)
end

function PartPool._Make(ClassName: ClassName): BasePart
	local Part = Instance.new(ClassName) :: BasePart
	Part.Anchored = true
	Part.CanCollide = false
	Part.CanQuery = false
	Part.CanTouch = false
	Part.TopSurface = Enum.SurfaceType.Smooth
	Part.BottomSurface = Enum.SurfaceType.Smooth
	Part.CFrame = PARK
	Part.Parent = PartPool.GetFolder()
	PartPool._Pooled[Part] = true
	return Part
end

return PartPool
