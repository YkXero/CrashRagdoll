--!strict

-- Uses the server clock so everyone sees the same motion.
local HazardMotion = {}

--- The Mover's offset from its rest pivot at Time.
function HazardMotion.Offset(Type: string, Time: number, Tuning: { [string]: number }): CFrame
	if Type == "WreckingBall" then
		return HazardMotion._Swing(Time, Tuning)
	elseif Type == "Spinner" then
		return CFrame.Angles(0, Time / Tuning.Period * math.pi * 2, 0)
	elseif Type == "Ram" then
		return CFrame.new(0, 0, -HazardMotion._RamOut(Time, Tuning) * Tuning.Reach)
	end
	return CFrame.identity
end

--- A pendulum about the pivot's X axis.
function HazardMotion._Swing(Time: number, Tuning: { [string]: number }): CFrame
	local Angle = math.rad(Tuning.Swing) * math.sin(Time / Tuning.Period * math.pi * 2)
	return CFrame.Angles(Angle, 0, 0)
end

--- How far out the ram is (0 = in, 1 = all the way out) at Time.
function HazardMotion._RamOut(Time: number, Tuning: { [string]: number }): number
	local Phase = Time % Tuning.Period
	if Phase < Tuning.Punch then
		return Phase / Tuning.Punch
	end
	Phase -= Tuning.Punch
	if Phase < Tuning.Hold then
		return 1
	end
	Phase -= Tuning.Hold
	if Phase < Tuning.Retract then
		return 1 - Phase / Tuning.Retract
	end
	return 0
end

return HazardMotion
