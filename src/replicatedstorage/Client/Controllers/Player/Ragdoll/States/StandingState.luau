-- MODULES
local StateBase = require(script.Parent.StateBase)

local StandingState = StateBase.Extend("Standing")

function StandingState:Enter()
	StateBase.Enter(self)
	local Humanoid = self.Machine.Humanoid
	if Humanoid:GetState() == Enum.HumanoidStateType.Physics then
		Humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end

return StandingState
