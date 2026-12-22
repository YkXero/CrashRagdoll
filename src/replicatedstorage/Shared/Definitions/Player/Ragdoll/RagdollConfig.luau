--!strict

return {
	JointFrictionScale = 0.35, -- × the friction Roblox gives each joint (already scaled by limb mass); lower = floppier
	Body = { -- every body part's physics (CustomPhysicalProperties)
		Density = 0.7,
		Friction = 0.5,
		Elasticity = 0.05,
		FrictionWeight = 1,
		ElasticityWeight = 1,
	},
	StiffJoints = { -- joints never made physical or limp
		Root = true, -- holds the HumanoidRootPart to the hips (camera + network root follow the body)
	},
	LaunchShare = { -- share of a launch's speed each part starts with; the rest lags behind and flops
		UpperTorso = 1,
		LowerTorso = 1,
		HumanoidRootPart = 1,
		Head = 0.7,
		LeftUpperArm = 0.55,
		RightUpperArm = 0.55,
		LeftUpperLeg = 0.6,
		RightUpperLeg = 0.6,
		LeftLowerArm = 0.35,
		RightLowerArm = 0.35,
		LeftLowerLeg = 0.4,
		RightLowerLeg = 0.4,
		LeftHand = 0.2,
		RightHand = 0.2,
		LeftFoot = 0.25,
		RightFoot = 0.25,
	},
	LaunchTumble = 4, -- random spin (rad/s) given to the torso at launch, so no two throws fly the same
	CrashLaunch = { -- thrown off a crash, from the vehicle's speed before the hit (all grow with speed)
		Carry = 1.6, -- × that velocity (flies on past the car)
		LiftPerSpeed = 0.55, -- studs/s up per studs/s of speed
		MaxLift = 80,
		FlipPerSpeed = 0.06, -- rad/s of head-first flip over the front per studs/s
		MaxFlip = 6,
	},
	WallLaunch = { -- thrown off smashing through a wall: CrashLaunch, made random (all grow with speed)
		YawPerSpeed = 0.45, -- degrees the throw may turn either side, per studs/s
		MaxYaw = 45,
		PitchPerSpeed = 0.35, -- degrees it may tip further up, per studs/s
		MaxPitch = 30,
		Power = { 0.8, 1.3 }, -- random share of the throw's speed
		TumblePerSpeed = 0.1, -- rad/s of random spin per studs/s
		MaxTumble = 10,
	},
	GetUp = {
		RiseSpring = { tension = 170, friction = 26 }, -- lying -> standing (~0.35 s)
		RiseDone = 0.97, -- share of the rise done = hand back to the Humanoid
	},
	SeatedPose = { -- joint angles (degrees, X/Y/Z) held while riding; joints not listed stay straight
		LeftHip = { 85, 0, 0 },
		RightHip = { 85, 0, 0 },
		LeftKnee = { -20, 0, 0 }, -- legs stretched forward: the seats sit low (art/vehicles CUSHION)
		RightKnee = { -20, 0, 0 },
		LeftShoulder = { 30, 0, 22 }, -- upper arms forward-down and in toward the wheel
		RightShoulder = { 30, 0, -22 },
		LeftElbow = { 55, 0, 0 }, -- forearms bent up so the hands rest on the wheel's rim
		RightElbow = { 55, 0, 0 },
	},
	DrivingPose = { -- added to SeatedPose by the driver's input (degrees X/Y/Z per joint, at full input)
		Steer = { -- full right (wheel turns clockwise); left mirrors it
			LeftShoulder = { 14, 0, -10 }, -- left hand up and out along the rim
			RightShoulder = { -14, 0, -10 }, -- right hand down and in
			Waist = { 0, 0, -8 }, -- leans into the turn
			Neck = { 0, -15, 0 }, -- looks into the turn
		},
		Throttle = { -- full gas; braking mirrors it (thrown forward)
			Waist = { 6, 0, 0 }, -- pushed back into the seat
			Neck = { 5, 0, 0 },
		},
		Spring = { tension = 180, friction = 22 }, -- how fast the body follows the input
	},
	RidingArms = { -- while riding, the arm joints track the pose firmly instead of wobbling
		Joints = { "LeftShoulder", "RightShoulder", "LeftElbow", "RightElbow", "LeftWrist", "RightWrist" },
		AngularStrength = 2, -- × Roblox's default tracking stiffness
		AngularDamping = 6, -- 1 = critically damped; measured: 6 halves the arms' buzz vs 1.2
	},
	SeatHold = { -- holds the rider on the seat until the crash (AlignPosition / AlignOrientation, rigid)
		MaxForce = 1e6,
		MaxTorque = 1e6,
	},
	CameraSpring ={ tension = 120, friction = 22 }, -- how softly the camera follows a ragdoll (smooths bounces)
	CameraRideLead = 0.1, -- seconds of velocity the camera aims ahead while riding (spring lag is friction/tension = 0.18)
	CameraHandBack = 0.05, -- studs from the standing focus at which the normal camera takes over again
	CameraFocusHeight = 1.5, -- studs above the root the normal camera looks at
	CameraMaxOffset = 6, -- studs: a camera focus further from the root than this is stale (a fresh character)
	GetUpLift = 0.3, -- studs above standing height when put back upright
}
