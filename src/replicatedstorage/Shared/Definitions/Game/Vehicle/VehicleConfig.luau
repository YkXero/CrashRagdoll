--!strict

return {
	Car = {
		Model = "Car", -- ReplicatedStorage.Assets.Vehicles.<Model>
		MaxSpeed = 130, -- studs/s forward
		Acceleration = 55, -- studs/s²
		ReverseSpeed = 25, -- studs/s backward
		ReverseAcceleration = 25, -- studs/s²
		BrakeDecel = 90, -- studs/s² when the throttle is against the way the car rolls
		BrakeSpeed = 2, -- studs/s: slower than this, the throttle drives instead of braking
		CoastDecel = 8, -- studs/s² slow-down with no throttle
		SteerAngle = 28, -- degrees of the front wheels at full lock, standing still
		SteerAngleAtTopSpeed = 9, -- degrees at MaxSpeed (less lock when fast, or it rolls over)
		SteerSpring = { tension = 120, friction = 20 }, -- how fast the wheels turn to the input
		WheelRadius = 1.2,
		Suspension = {
			RestLength = 1.6, -- studs from the wheel hub down to the wheel centre, uncompressed
			Stiffness = 220, -- spring force per stud of compression, per unit of the wheel's mass share
			Damping = 22,
		},
		GripRate = 12, -- how fast sideways sliding is cancelled (per second); lower = drifts more
		CrashDecel = 800, -- studs/s² of horizontal slow-down that counts as hitting something
		CrashSpeed = 45, -- studs/s lost in one hit on something solid that throws the rider off (softer = bump)
		RampLift = 0.5, -- pushed up more than this (0.5 = 30°) is a ramp, not a crash
		LandCrash = 30, -- studs/s: a landing this hard on anything but its wheels (roof, side, nose) throws the rider off
		LandUpright = 0.6, -- the landing's push along the vehicle's up below this = not on its wheels
		FlipTime = 0.6, -- seconds upside down before the rider falls off
		Toughness = 250, -- damage it takes (DamageConfig) before smashing a breakable at its EjectSpeed throws the rider off
	},
	Sedan = {
		Model = "Sedan",
		MaxSpeed = 130,
		Acceleration = 55,
		ReverseSpeed = 25,
		ReverseAcceleration = 25,
		BrakeDecel = 90,
		BrakeSpeed = 2,
		CoastDecel = 8,
		SteerAngle = 28,
		SteerAngleAtTopSpeed = 9,
		SteerSpring = { tension = 120, friction = 20 },
		WheelRadius = 1.3,
		Suspension = { RestLength = 1.6, Stiffness = 220, Damping = 22 },
		GripRate = 12,
		CrashDecel = 800,
		CrashSpeed = 45,
		RampLift = 0.5,
		LandCrash = 30,
		LandUpright = 0.6,
		FlipTime = 0.6,
		Toughness = 250,
	},
	Coupe = { -- quicker and a bit looser than the Sedan
		Model = "Coupe",
		MaxSpeed = 150,
		Acceleration = 65,
		ReverseSpeed = 25,
		ReverseAcceleration = 25,
		BrakeDecel = 95,
		BrakeSpeed = 2,
		CoastDecel = 8,
		SteerAngle = 28,
		SteerAngleAtTopSpeed = 8,
		SteerSpring = { tension = 130, friction = 20 },
		WheelRadius = 1.35,
		Suspension = { RestLength = 1.6, Stiffness = 220, Damping = 22 },
		GripRate = 11,
		CrashDecel = 800,
		CrashSpeed = 45,
		RampLift = 0.5,
		LandCrash = 30,
		LandUpright = 0.6,
		FlipTime = 0.6,
		Toughness = 250,
	},
}
