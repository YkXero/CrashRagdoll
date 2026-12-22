--!strict

return {
	MinImpact = 12, -- studs/s of sudden velocity change that counts as a hit; damage is what's above it
	BelowShare = 0.3, -- hits from under the vehicle (hard landings) count this much
	AboveShare = 2, -- hits on the roof (rollovers, landing upside down) count this much: roofs cave in
	WheelCrush = 1, -- studs of crumple at a wheel's hub (summed over hits, not from below) before it's torn off
	BreakableGrace = 0.15, -- seconds after a breakable smash whose slow-down isn't a second hit
	Crush = { -- a hit crumples the vehicle back along it, like a crumple zone (Utils/Instances/MeshDents)
		DepthPerSpeed = 0.035, -- studs crushed at the contact per studs/s of damage
		MaxDepth = 3, -- studs, one hit
		ZonePerDepth = 2, -- studs behind the contact that fold = MinZone + this × depth
		MinZone = 1.5,
		Width = 2.5, -- studs to the sides that crush (and damage parts), at MinImpact
		WidthPerSpeed = 0.05, -- + studs per studs/s of damage
		MaxWidth = 7,
		Wrinkle = 0.22, -- buckling, share of the crush (more looks torn, not folded)
		WrinkleSize = 1.8, -- studs between folds (much under 2× the mesh's 0.5 grid looks spiky)
		MaxTotal = 4.5, -- studs a point can end up from where it was built
	},
	Spread = { -- every hit shakes the whole body a little, not just where it hit (Helpers/Damage)
		PanelShare = 0.12, -- panels outside the hit take this share of its damage (wheels don't)
		SpeedPerDent = 10, -- one small dent somewhere else on the body per this many studs/s of damage
		MaxDents = 5,
		DepthPerSpeed = 0.01, -- studs per studs/s of damage
		MaxDepth = 0.5,
		Zone = 1.2, -- studs deep each small dent folds
		Width = 2.5,
	},
	Jolt = { -- a hit (not from below) kicks the car's body around (CarPhysics:Jolt)
		PitchPerSpeed = 0.02, -- rad/s per studs/s of damage: rear up on a front hit, tips away on a side hit
		YawPerSpeed = 0.025, -- rad/s per studs/s, an off-centre hit spins it around
		Max = 2.5, -- rad/s
	},
	Health = { -- damage a part takes before it comes off (less the further it is from the hit)
		Bumper = 12,
		Hood = 28,
		Trunk = 28,
		Door = 35,
		Wheel = 90, -- about two hard hits on its corner: it comes off once that corner is wrecked
	},
	Slam = { -- the crash that throws the rider off: the car stops in the wall, nose crushed, rear kicked up
		Embed = 0.15, -- share of its speed a car keeps going into a breakable wall (stops in the hole)
		Rebound = 0.15, -- share of its speed it bounces back off something solid
		Crush = 0.5, -- × the speed lost in the wall: extra crush at the nose (breakable walls)
		HopPerSpeed = 0.2, -- studs/s up per studs/s of speed
		MaxHop = 20,
		PitchPerSpeed = 0.035, -- rad/s the rear kicks up over the nose, per studs/s
		MaxPitch = 4,
		TwistPerSpeed = 0.015, -- rad/s of random yaw per studs/s, so no two slams land the same
		MaxTwist = 1.5,
	},
	Rollover = { -- landing crash (on its roof, side or nose): it bounces and tumbles on, never the wall slam
		Keep = 0.75, -- share of its sliding speed it keeps
		Bounce = 0.35, -- share of its falling speed it bounces back up with
		RollPerSpeed = 0.03, -- rad/s of tumble along the way it slides, per studs/s
		MaxRoll = 4,
		Twist = 1, -- rad/s random spin, so no two rollovers go the same
	},
	Wreck = { -- after the crash that throws the rider off, the vehicle is a wreck
		LooseShare = 0.25, -- every part damaged past this share of its Health comes off in the crash
		Suspension = 0.4, -- × suspension stiffness: it sags
		Grip = 0.3, -- × grip: it slides
		Drag = 45, -- studs/s² it scrapes to a stop with
	},
	Loose = { -- a part knocked off
		Keep = 0.5, -- share of the vehicle's velocity from before the hit
		Lift = 0.45, -- up, × impact
		Scatter = 0.25, -- random, × impact
		Spin = 14, -- rad/s, random
		WheelBoost = 1.6, -- a wheel is thrown this much harder (lift and scatter), and keeps rolling
		Density = 0.4,
	},
}
