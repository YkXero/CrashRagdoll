--!strict

local MathUtils = {}

--- False for NaN and ±inf. DataStores can't save those: one in a profile makes the whole save fail.
function MathUtils.IsFinite(Value: number): boolean
	return Value == Value and Value ~= math.huge and Value ~= -math.huge
end

--- A random number between Range[1] and Range[2] (config ranges are written { Min, Max }).
function MathUtils.RandomRange(Range: { number }): number
	return Range[1] + math.random() * (Range[2] - Range[1])
end

return MathUtils
