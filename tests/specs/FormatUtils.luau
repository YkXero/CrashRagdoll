--!strict

local FormatUtils = require("../../src/replicatedstorage/Shared/Utils/Data/FormatUtils")

return {
	["Abbreviate leaves small numbers alone"] = function()
		assert(FormatUtils.Abbreviate(0) == "0")
		assert(FormatUtils.Abbreviate(999) == "999")
	end,

	["Abbreviate keeps three significant digits"] = function()
		assert(FormatUtils.Abbreviate(1234) == "1.23K")
		assert(FormatUtils.Abbreviate(12345) == "12.3K")
		assert(FormatUtils.Abbreviate(123456) == "123K")
		assert(FormatUtils.Abbreviate(-1500) == "-1.5K")
	end,

	["Abbreviate picks the right suffix at exact powers of 1000"] = function()
		assert(FormatUtils.Abbreviate(1e3) == "1K")
		assert(FormatUtils.Abbreviate(1e6) == "1M")
		assert(FormatUtils.Abbreviate(1e9) == "1B")
		assert(FormatUtils.Abbreviate(999999) == "999K")
	end,

	["Abbreviate has no floating point drift"] = function()
		assert(FormatUtils.Abbreviate(2300) == "2.3K") -- was 2.29K
		for Value = 1000, 99999 do
			local Step = if Value < 10000 then 10 else 100
			local Expected = math.floor(Value / Step) * Step
			local Text = string.gsub(FormatUtils.Abbreviate(Value), "K$", "")
			local Shown = math.round((tonumber(Text) :: number) * 1000)
			assert(Shown == Expected, `{Value} shows as {Text}K`)
		end
	end,

	["Commas groups thousands"] = function()
		assert(FormatUtils.Commas(123) == "123")
		assert(FormatUtils.Commas(1373) == "1,373")
		assert(FormatUtils.Commas(123456) == "123,456")
		assert(FormatUtils.Commas(-1234567) == "-1,234,567")
	end,

	["NaN shows as 0"] = function()
		assert(FormatUtils.Abbreviate(0 / 0) == "0")
		assert(FormatUtils.Commas(0 / 0) == "0")
	end,
}
