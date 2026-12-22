--!strict

return {
	Parts = { -- body part -> the popup's name when one hit breaks different kinds of its bones
		Head = "SKULL",
		UpperTorso = "CHEST",
		LowerTorso = "PELVIS",
		LeftUpperArm = "LEFT ARM",
		RightUpperArm = "RIGHT ARM",
		LeftLowerArm = "LEFT FOREARM",
		RightLowerArm = "RIGHT FOREARM",
		LeftHand = "LEFT HAND",
		RightHand = "RIGHT HAND",
		LeftUpperLeg = "LEFT LEG",
		RightUpperLeg = "RIGHT LEG",
		LeftLowerLeg = "LEFT SHIN",
		RightLowerLeg = "RIGHT SHIN",
		LeftFoot = "LEFT FOOT",
		RightFoot = "RIGHT FOOT",
	},
	MinImpact = 40, -- studs/s of sudden speed change on a body part that breaks a bone
	SpeedPerBone = 12, -- studs/s past MinImpact for each extra bone
	MaxPerHit = 8, -- bones one part loses in one hit
	ContactMargin = 1, -- studs around a part where something must be (a limb yanked by the body doesn't count)
	PartCooldown = 0.25, -- seconds before the same part can break again (one hit spans a few frames)
	BigHit = 5, -- bones in one frame that make a big break (louder snap, red popup); the skull always is
	Shake = 0.6, -- × the impact speed, as camera hit strength
	Ride = { -- hits on our vehicle while riding break bones in the body part nearest the hit
		MinStrength = 20, -- vehicle hit strength (DamageConfig: studs/s past its MinImpact) that breaks a bone
		StrengthPerBone = 10, -- strength past MinStrength for each extra bone
		ThrowGrace = 0.25, -- seconds after the throw a vehicle hit still counts (the crash itself)
	},
	Loose = { -- a body part's joint once one of its bones is broken
		FrictionScale = 0, -- × its joint friction
		ExtraAngle = 35, -- degrees added to its swing and twist limits (it bends the wrong way)
	},
	Sounds = { -- Assets.Sounds.Bones
		Volume = { 0.5, 1 }, -- one bone .. BigHit bones
		Pitch = { 0.9, 1.15 },
	},
	FeedSize = 5, -- break popups on screen at once
}
