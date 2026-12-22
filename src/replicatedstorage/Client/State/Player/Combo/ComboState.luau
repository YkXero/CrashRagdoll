--!strict

-- SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- PACKAGES
local Charm = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("charm")) :: any

local ComboState = {}

--- Body parts broken in the running combo; 0 = none (Charm atom of number).
ComboState.Count = Charm.atom(0)

--- os.clock() when the combo runs out unless another break extends it (Charm atom of number).
ComboState.Deadline = Charm.atom(0)

function ComboState.Set(Count: number, Deadline: number)
	ComboState.Count(Count)
	ComboState.Deadline(Deadline)
end

function ComboState.Reset()
	ComboState.Set(0, 0)
end

return ComboState
