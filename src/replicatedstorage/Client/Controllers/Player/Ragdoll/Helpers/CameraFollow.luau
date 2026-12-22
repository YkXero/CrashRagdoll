-- SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local Janitor = require(Packages:WaitForChild("Janitor"))
local Ripple = require(Packages:WaitForChild("Ripple")) :: any

-- MODULES
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Definitions = Shared:WaitForChild("Definitions"):WaitForChild("Player")
local RagdollConfig = require(Definitions:WaitForChild("Ragdoll"):WaitForChild("RagdollConfig"))

local CameraFollow = {}
CameraFollow.__index = CameraFollow

function CameraFollow.new(Humanoid: Humanoid, Root: BasePart)
	local self = setmetatable({}, CameraFollow)
	self.Humanoid = Humanoid
	self.Root = Root
	self.Janitor = Janitor.new()
	self.Active = false
	self.Returning = false
	self.Offset = Vector3.zero
	self.Lead = 0
	self.Motion = nil
	self.Focus = nil :: BasePart?
	return self
end

function CameraFollow:Start()
	self.Returning = false
	if self.Active then
		return
	end
	local Camera = workspace.CurrentCamera
	self.Active = true
	self.Offset = Camera.Focus.Position - self.Root.Position
	-- right after a respawn the camera is still at the old spot
	if self.Offset.Magnitude > RagdollConfig.CameraMaxOffset then
		self.Offset = Vector3.yAxis * RagdollConfig.CameraFocusHeight + self.Humanoid.CameraOffset
	end

	local Focus = Instance.new("Part")
	Focus.Name = "RagdollCameraFocus"
	Focus.Anchored = true
	Focus.CanCollide = false
	Focus.CanQuery = false
	Focus.CanTouch = false
	Focus.Transparency = 1
	Focus.Size = Vector3.one * 0.2
	Focus.Position = self.Root.Position + self.Offset
	Focus.Parent = Camera
	self.Focus = self.Janitor:Add(Focus)

	self.Motion = Ripple.createMotion(Focus.Position)
	self.Janitor:Add(function()
		self.Motion:destroy()
	end)
	Camera.CameraSubject = Focus

	self.Janitor:Add(RunService.RenderStepped:Connect(function(DeltaTime)
		self:_Step(DeltaTime)
	end))
end

--- Eases back onto the standing focus, then gives the camera back to the Humanoid.
function CameraFollow:Stop()
	if self.Active then
		self.Returning = true
	end
end

--- Seconds of the root's velocity the followed point runs ahead (0 = none).
function CameraFollow:SetLead(Seconds: number)
	self.Lead = Seconds
end

function CameraFollow:_Step(DeltaTime: number)
	local Target = self.Root.Position + self.Offset + self.Root.AssemblyLinearVelocity * self.Lead
	self.Motion:spring(Target, RagdollConfig.CameraSpring)
	local Position = self.Motion:step(DeltaTime)
	if self.Focus then
		self.Focus.Position = Position
	end
	if self.Returning and (Position - Target).Magnitude < RagdollConfig.CameraHandBack then
		self:_Release()
	end
end

function CameraFollow:_Release()
	local Camera = workspace.CurrentCamera
	if Camera.CameraSubject == self.Focus then
		-- the current character: ours may already be gone
		local Character = Players.LocalPlayer.Character
		local Current = Character and Character:FindFirstChildOfClass("Humanoid")
		Camera.CameraSubject = Current or self.Humanoid
	end
	self.Active = false
	self.Returning = false
	self.Focus = nil
	self.Janitor:Cleanup()
end

function CameraFollow:Destroy()
	if self.Active then
		self:_Release()
	end
	self.Janitor:Destroy()
end

return CameraFollow
