--!strict

return {
	Vehicles = { "Sedan", "Coupe" }, -- VehicleConfig ids, picked at random per car
	Speed = { 75, 115 }, -- studs/s, picked per lane: every car in a lane drives the same speed
	Interval = { 1.5, 3.5 }, -- seconds between two cars starting in a lane
	MinGap = 35, -- studs: no new car while another is this close to the lane's start
	MaxCars = 90, -- per player; past this, lanes wait
	ActiveRange = 450, -- studs from a lane's middle within which it runs: the highways near us, not all 40 lanes
	HoldAccel = 320, -- studs/s²: the most the drive pushes a car (gravity included); a harder hit wins
	HoldTurn = 1500, -- torque per unit of mass holding the heading
	PathGain = 6, -- per second: how hard a car is pulled back onto its path
	VelocityStep = 0.3, -- studs/s: smaller drive changes aren't written (saves constraint writes)
	TurnResponse = 25, -- AlignOrientation responsiveness
	KnockDistance = 4, -- studs off its path that make a car a wreck
	KnockAngle = 25, -- degrees off its heading that make a car a wreck
	WreckLifetime = 5, -- seconds a wreck stays
	MaxWrecks = 5, -- per highway; past this the oldest go, so pile-ups clear
	FallLimit = -50, -- studs: below this, a car is removed
	Avoid = { -- a wreck ahead in its lane (a traffic wreck, our crashed car): a car moves to a clear lane
		Lookahead = 1.2, -- seconds of its own speed ahead it looks
		MinLookahead = 40, -- studs, at the least
		Width = 6, -- studs either side of its path that count as in the way
		ClearBehind = 25, -- studs a target lane must be clear behind it (a car coming up)...
		ClearAhead = 35, -- ...and ahead of it
		Cooldown = 2, -- seconds between two lane changes of one car
		LaneSpring = { tension = 40, friction = 13 }, -- the slide across (~1.2 s)
		Nose = 0.5, -- share of the slide the nose turns into (all of it swung faster than the car turns: a knock)
		SpeedSpring = { tension = 20, friction = 9 }, -- easing to the new lane's speed
	},
	Crash = { -- once our vehicle is wrecked (Toughness), running into a driving car throws the rider off
		MinImpact = 35, -- studs/s closing speed into the car's surface; softer = just a shove
		Range = 40, -- studs between the two cars' centres within which we check
		Lookahead = 2, -- physics steps of closing movement checked ahead
		Carry = 0.8, -- × the traffic car's velocity added to ours, for the rider and the wreck
		DriveSpeed = 8, -- studs/s: slower than this, the rider is thrown the way the car pushed, not the way we drove
	},
	Launch = { -- how a car hit throws you, always up: riding, the way you drove; lying limp, a random way
		Carry = 0.9, -- × the impact speed, along the ground
		LiftPerSpeed = 0.8, -- studs/s up per studs/s of impact
		MinLift = 50,
		MaxLift = 120,
		TumblePerSpeed = 0.1, -- rad/s of random spin per studs/s
		MaxTumble = 10,
	},
	Hit = { -- a driving car running into the limp ragdoll throws it (all from the car's speed)
		Margin = 1.5, -- studs around the car's box that count as touching
		MinSpeed = 15, -- studs/s: slower cars just push
		Carry = 1.3, -- × the car's velocity
		LiftPerSpeed = 0.5, -- studs/s up per studs/s
		MaxLift = 60,
		FlipPerSpeed = 0.06, -- rad/s of tumble per studs/s
		MaxFlip = 6,
		Cooldown = 0.6, -- seconds before the same car can throw it again
	},
}
