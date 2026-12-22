--!strict

-- CONSTANTS
local UP_SHARE = 0.6 -- upward speed as a share of the forward speed

return function(Context, Targets: { Player }, Speed: number?)
	local RagdollService = Context.Manager:GetController("RagdollService")
	local Launch = math.max(Speed or 0, 0)
	local Count = 0
	for _, Player in Targets do
		local Character = Player.Character
		local Root = Character and Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local Velocity = if Root and Launch > 0
			then (Root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit * Launch + Vector3.yAxis * Launch * UP_SHARE
			else nil
		if RagdollService:Ragdoll(Player, Velocity) then
			Count += 1
		end
	end
	return `Ragdolled {Count} player(s)`
end
