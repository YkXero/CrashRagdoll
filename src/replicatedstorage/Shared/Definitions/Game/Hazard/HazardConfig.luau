--!strict

return {
	Crash = { -- a hazard running into our vehicle (or it into one) throws the rider off
		MinImpact = 25, -- studs/s closing speed into the hazard's surface; softer = just a bump
		Lookahead = 2, -- physics steps of closing movement checked ahead
		Carry = 1.4, -- × the hazard's velocity added to ours, for the rider and the wreck
		Reach = 40, -- studs past a hazard's own size within which we check
	},
	Hit = { -- a hazard running into the limp ragdoll throws it (RagdollController:Rammed)
		Margin = 1.5, -- studs around a moving part that count as touching
		MinSpeed = 12, -- studs/s: slower just pushes
		Carry = 1.5,
		LiftPerSpeed = 0.6,
		MaxLift = 70,
		FlipPerSpeed = 0.08,
		MaxFlip = 7,
		Cooldown = 0.5, -- seconds before the same hazard can throw it again
	},
	Types = {
		WreckingBall = { Period = 8, Swing = 27 }, -- seconds per swing there and back; degrees each side
		Spinner = { Period = 3 }, -- seconds per turn (negative = the other way)
		Ram = { -- punches out fast, holds, pulls back, waits
			Period = 3, -- seconds per cycle
			Reach = 18, -- studs the piston punches out
			Punch = 0.2, -- seconds to punch out
			Hold = 0.4, -- seconds held out
			Retract = 1, -- seconds to pull back
		},
	},
}
