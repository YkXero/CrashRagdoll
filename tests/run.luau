--!strict

local process = require("@lune/process")

local SPECS = {
	FormatUtils = require("./specs/FormatUtils"),
	MathUtils = require("./specs/MathUtils"),
	RateLimiter = require("./specs/RateLimiter"),
	TableUtils = require("./specs/TableUtils"),
} :: { [string]: { [string]: () -> () } }

local Passed, Failed = 0, 0
for SpecName, Spec in SPECS do
	for TestName, Test in Spec do
		local Ok, Problem = pcall(Test)
		if Ok then
			Passed += 1
		else
			Failed += 1
			print(`FAIL {SpecName}: {TestName}\n     {Problem}`)
		end
	end
end

print(`{Passed} passed, {Failed} failed`)
process.exit(if Failed > 0 then 1 else 0)
