--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Packages = ReplicatedStorage:WaitForChild("Packages")
local Charm = require(Packages:WaitForChild("charm")) :: any
local Janitor = require(Packages:WaitForChild("Janitor"))

-- MODULES
local State = ReplicatedStorage:WaitForChild("Client"):WaitForChild("State"):WaitForChild("Game")
local CourseState = require(State:WaitForChild("Course"):WaitForChild("CourseState"))
local Helpers = script.Parent:WaitForChild("Helpers")
local Crane = require(Helpers:WaitForChild("Crane"))
local XRay = require(Helpers:WaitForChild("XRay"))

-- CONSTANTS
local FOCUS_PART = "UpperTorso"

local ResultsController = {}
ResultsController.__index = ResultsController

function ResultsController.new(Character: Model, Manager)
	local self = setmetatable({}, ResultsController)
	self.Character = Character
	self.Manager = Manager
	self.Janitor = Janitor.new()
	self.Humanoid = Character:WaitForChild("Humanoid") :: Humanoid
	self.Crane = Crane.new()
	self.XRay = XRay.new(Character)
	self.Showing = false
	return self
end

function ResultsController:Initialize()
	self.BonesController = self.Manager:GetController(self.Character, "BonesController")
	self.Janitor:Add(Charm.subscribe(CourseState.Phase, function(Phase: CourseState.Phase)
		self:_PhaseChanged(Phase)
	end))
end

--- Results: show. Picking: hide (the Flyover takes the camera). Starting keeps it under the curtain.
function ResultsController:_PhaseChanged(Phase: CourseState.Phase)
	if Phase == "Results" then
		self:_Show()
	elseif Phase == "Picking" or Phase == "Driving" then
		self:_Hide()
	end
end

function ResultsController:_Show()
	local Focus = self.Character:FindFirstChild(FOCUS_PART) or self.Character:FindFirstChild("HumanoidRootPart")
	if self.Showing or self.Humanoid.Health <= 0 or not (Focus and Focus:IsA("BasePart")) then
		return
	end
	self.Showing = true
	self.Crane:Start(Focus)
	self.XRay:Show(self.BonesController:GetBroken())
end

function ResultsController:_Hide()
	if not self.Showing then
		return
	end
	self.Showing = false
	self.Crane:Stop(false)
	self.XRay:Hide()
end

function ResultsController:Destroy()
	self.Janitor:Destroy()
	self.Crane:Destroy() -- gives the camera back to the next character
	self.XRay:Destroy()
end

return ResultsController
