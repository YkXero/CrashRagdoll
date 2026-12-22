--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Charm = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("charm")) :: any

local RagdollState = {}

--- True while thrown during a run (Charm atom of boolean).
RagdollState.Steerable = Charm.atom(false)

function RagdollState.SetSteerable(Steerable: boolean)
	RagdollState.Steerable(Steerable)
end

return RagdollState
