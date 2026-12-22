--!strict

-- CONSTANTS
local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

local FormatUtils = {}

--- 1234 -> "1.23K". Always rounds down.
function FormatUtils.Abbreviate(Value: number): string
	if Value ~= Value then
		return "0"
	end
	local Sign = if Value < 0 then "-" else ""
	Value = math.floor(math.abs(Value))
	if Value < 1000 then
		return Sign .. tostring(Value)
	end
	local Tier = math.min(math.floor(math.log10(Value) / 3), #SUFFIXES - 1)
	local Scaled = Value / 10 ^ (Tier * 3)
	-- log10 can land a hair off at exact powers of 1000 (1e6 -> 5.9999...): fix the tier up.
	if Scaled >= 1000 and Tier < #SUFFIXES - 1 then
		Tier += 1
		Scaled /= 1000
	elseif Scaled < 1 and Tier > 0 then
		Tier -= 1
		Scaled *= 1000
	end
	local Decimals = if Scaled >= 100 then 0 elseif Scaled >= 10 then 1 else 2
	-- Floor the whole number, not Scaled: 2300 / 1000 * 100 is 229.99..., which showed as 2.29K.
	local Shown = math.floor(Value / 10 ^ (Tier * 3 - Decimals)) / 10 ^ Decimals
	local Text = string.format(`%.{Decimals}f`, Shown)
	if Decimals > 0 then
		Text = string.gsub(string.gsub(Text, "0+$", ""), "%.$", "") -- 1.50K -> 1.5K, 2.00M -> 2M
	end
	return Sign .. Text .. SUFFIXES[Tier + 1]
end

--- 1373 -> "1,373", 1234567 -> "1,234,567". Whole numbers (rounded down), sign kept.
function FormatUtils.Commas(Value: number): string
	if Value ~= Value then
		return "0"
	end
	local Sign = if Value < 0 then "-" else ""
	local Digits = tostring(math.floor(math.abs(Value)))
	local Text = string.reverse((string.gsub(string.reverse(Digits), "(%d%d%d)", "%1,")))
	return Sign .. string.gsub(Text, "^,", "")
end

return FormatUtils
