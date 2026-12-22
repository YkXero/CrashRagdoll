-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local Janitor = require(Packages.Janitor)
local Networker = require(Packages.Networker)

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Core.Logging.Log)
local BreakableConfig = require(Shared.Definitions.Game.Breakable.BreakableConfig)
local BreakableModel = require(Shared.Game.Breakable.BreakableModel)
local GeometryUtils = require(Shared.Utils.Math.GeometryUtils)
local MathUtils = require(Shared.Utils.Math.MathUtils)
local RateLimiter = require(Shared.Utils.Network.RateLimiter)

-- CONSTANTS
local BREAK_LIMIT = { Capacity = 12, RefillPerSecond = 6 } -- Broke reports per player
local REACH = 60 -- studs: a break must be this close to the player's character or vehicle
local MAX_SPEED = 400 -- studs/s: relayed debris velocity is clamped to this

local BreakableService = {}
BreakableService.__index = BreakableService

function BreakableService.new(Manager)
	local self = setmetatable({}, BreakableService)
	self.Manager = Manager
	self.Janitor = Janitor.new()
	self.Limiter = RateLimiter.new(BREAK_LIMIT)
	self.Props = {} :: { [string]: { Type: string, CFrame: CFrame, Size: Vector3 } }
	return self
end

function BreakableService:Initialize()
	self.VehicleService = self.Manager:GetController("VehicleService")
	self.Networker = Networker.server.new("BreakableService", self, {
		self.Broke,
	})
	self:_PrepareLayout()
	self.Janitor:Add(Players.PlayerRemoving:Connect(function(Player)
		self.Limiter:Forget(Player)
	end))
end

--- Rebuilds the player's breakables (fresh, unbroken).
function BreakableService:Reset(Player: Player)
	self.Networker:fire(Player, "Reset")
end

--- Client -> server. The player broke PropId at Point; pieces fly at about Velocity, Radius studs around.
function BreakableService:Broke(Player: Player, PropId: unknown, Point: unknown, Velocity: unknown, Radius: unknown)
	if type(PropId) ~= "string" or typeof(Point) ~= "Vector3" or typeof(Velocity) ~= "Vector3" or type(Radius) ~= "number" then
		return
	end
	local Prop = self.Props[PropId]
	if not Prop or not self.Limiter:Consume(Player) then
		return
	end
	if not (MathUtils.IsFinite(Point.Magnitude) and MathUtils.IsFinite(Velocity.Magnitude) and MathUtils.IsFinite(Radius)) then
		return
	end
	local TypeConfig = BreakableConfig.Types[Prop.Type]
	if TypeConfig.Dent then -- never breaks: nothing to show the others
		return
	end
	if not GeometryUtils.IsInBox(Point, Prop.CFrame, Prop.Size, TypeConfig.MaxRadius) or not self:_IsNear(Player, Point) then
		return
	end
	local Speed = math.min(Velocity.Magnitude, MAX_SPEED)
	local Clamped = if Speed > 0 then Velocity.Unit * Speed else Vector3.zero
	self.Networker:fireAllExcept(Player, "OtherBroke", PropId, Point, Clamped, math.clamp(Radius, 0, TypeConfig.MaxRadius))
end

function BreakableService:_IsNear(Player: Player, Point: Vector3): boolean
	local Character = Player.Character
	local Root = Character and Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if Root and (Root.Position - Point).Magnitude <= REACH then
		return true
	end
	local Vehicle = self.VehicleService:GetVehicle(Player)
	return Vehicle ~= nil and (Vehicle:GetPivot().Position - Point).Magnitude <= REACH
end

--- Validates and stamps Workspace.Map.Breakables, then moves it to ReplicatedStorage.Assets.
function BreakableService:_PrepareLayout()
	local Map = workspace:FindFirstChild("Map")
	local Layout = Map and Map:FindFirstChild(BreakableModel.Folder)
	local Assets = ReplicatedStorage:FindFirstChild("Assets")
	if not Assets then
		Log.warn("[BreakableService] no ReplicatedStorage.Assets")
		return
	end
	if not Layout then
		Layout = Instance.new("Folder")
		Layout.Name = BreakableModel.Folder
	end

	local Overlap = OverlapParams.new()
	Overlap.FilterType = Enum.RaycastFilterType.Include
	Overlap.FilterDescendantsInstances = if Map then { Map } else {}
	local Margin = Vector3.one * BreakableConfig.TouchMargin * 2

	for Index, Prop in Layout:GetChildren() do
		local Problem = BreakableModel.Validate(Prop, BreakableConfig.Types)
		if Problem then
			Log.warn(`[BreakableService] {Prop:GetFullName()}: {Problem}; removed`)
			Prop:Destroy()
			continue
		end
		local Id = tostring(Index)
		Prop:SetAttribute(BreakableModel.IdAttribute, Id)
		for _, Part in BreakableModel.GetParts(Prop) do
			local Grounded = false
			for _, Hit in workspace:GetPartBoundsInBox(Part.CFrame, Part.Size + Margin, Overlap) do
				if not Hit:IsDescendantOf(Layout) and Hit.Anchored and Hit.CanCollide then
					Grounded = true
					break
				end
			end
			Part:SetAttribute(BreakableModel.GroundedAttribute, Grounded)
		end
		local BoxCFrame, BoxSize
		if Prop:IsA("Model") then
			BoxCFrame, BoxSize = Prop:GetBoundingBox()
		else
			BoxCFrame, BoxSize = (Prop :: BasePart).CFrame, (Prop :: BasePart).Size
		end
		self.Props[Id] = { Type = Prop:GetAttribute(BreakableModel.TypeAttribute), CFrame = BoxCFrame, Size = BoxSize }
	end
	Layout.Parent = Assets
end

function BreakableService:Destroy()
	self.Janitor:Destroy()
	self.Networker:destroy()
end

return BreakableService
