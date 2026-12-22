--!strict

local DesignTokens = {
	Fonts = {
		Display = Enum.Font.FredokaOne, -- rounded (big numbers, titles)
		Heavy = Enum.Font.GothamBlack, -- straight and heavy (HUD labels)
		Title = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold), -- FontFace: names, big buttons
		Label = Font.new("rbxasset://fonts/families/HighwayGothic.json"), -- FontFace: road-sign labels and numbers
	},
	DriveButton = {
		Size = 170, -- px at 1080p
		Margin = 60, -- from the screen's bottom corner
		Gap = 30, -- between the two buttons of a pair
		Background = Color3.fromRGB(20, 20, 26),
		BackgroundTransparency = 0.35,
		Stroke = Color3.fromRGB(255, 255, 255),
		StrokeThickness = 4,
		StrokeTransparency = 0.2,
		Text = Color3.fromRGB(255, 255, 255),
		TextSize = 0.4, -- share of the button's size
		PressedScale = 0.86,
		PressSpring = { tension = 700, friction = 24 },
		ReleaseSpring = { tension = 420, friction = 16 }, -- overshoots a little coming back
	},
	Colors = { -- shared palette: asphalt plates, road-paint yellow
		Text = Color3.fromRGB(240, 240, 232),
		Muted = Color3.fromRGB(150, 154, 166),
		Yellow = Color3.fromRGB(255, 200, 30),
		Empty = Color3.fromRGB(82, 86, 98), -- disabled, unfilled
		Divider = Color3.fromRGB(70, 74, 86),
		Ink = Color3.fromRGB(14, 14, 18),
	},
	Icons = { -- art/ui/build_ui.py: white + gray facets, tinted with ImageColor3
		Road = "rbxassetid://103876197959879",
		Trophy = "rbxassetid://127019254880265",
		Bone = "rbxassetid://135166541574031",
		ChevronLeft = "rbxassetid://86675719948302",
		ChevronRight = "rbxassetid://113507662618352",
		Play = "rbxassetid://93976096216689",
	},
	Plate = { -- dark panel chrome (cards, arrow buttons): gradient fill, lit top edge, dark outline
		Fill = ColorSequence.new(Color3.fromRGB(54, 58, 68), Color3.fromRGB(28, 30, 38)), -- top -> bottom
		FillTransparency = 0.06,
		Edge = Color3.fromRGB(120, 126, 140), -- inner stroke, fades out downwards
		EdgeTransparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.6, 1),
			NumberSequenceKeypoint.new(1, 1),
		}),
		EdgeThickness = 3, -- px at 1080p
		OutlineThickness = 3,
		OutlineTransparency = 0.15,
		AccentHeight = 6, -- the yellow bar across a card's top
	},
	Button = { -- big call to action (PLAY): two flat tones split in the middle, lit top edge, dark lip
		Yellow = {
			Fill = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 218, 74)),
				ColorSequenceKeypoint.new(0.499, Color3.fromRGB(255, 206, 44)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(250, 186, 12)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(238, 166, 0)),
			}),
			Edge = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 242, 160)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 206, 44)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(176, 110, 0)),
			}),
			EdgeTransparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.5, 1),
				NumberSequenceKeypoint.new(1, 0),
			}),
			Outline = Color3.fromRGB(40, 26, 4),
			Text = Color3.fromRGB(32, 24, 6),
		},
		Dark = { -- the second choice next to a yellow one (CHANGE COURSE)
			Fill = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(92, 98, 114)),
				ColorSequenceKeypoint.new(0.499, Color3.fromRGB(80, 86, 100)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(62, 66, 78)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(50, 54, 64)),
			}),
			Edge = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(170, 176, 190)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(80, 86, 100)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(24, 26, 32)),
			}),
			EdgeTransparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.5, 1),
				NumberSequenceKeypoint.new(1, 0),
			}),
			Outline = Color3.fromRGB(14, 14, 18),
			Text = Color3.fromRGB(240, 240, 232),
		},
		Width = 360,
		Height = 120,
		TextSize = 64,
		IconSize = 44,
		Gap = 14,
		EdgeThickness = 4,
		OutlineThickness = 4,
		OutlineTransparency = 0.15,
		HoverScale = 1.04,
		PressedScale = 0.94,
		ButtonSpring = { tension = 500, friction = 22 },
	},
	Picker = { -- course picker layout
		DisplayOrder = 10, -- above the Curtain
		Margin = 40, -- px at 1080p, from the screen edges
		Card = {
			Width = 880,
			Padding = 22,
			Gap = 6,
			TagSize = 26,
			NameSize = 78,
			StatSize = 30,
			LabelSize = 24,
			IconSize = 34,
			StatGap = 10,
			DividerGap = 40,
		},
		Arrow = { Size = 96, IconSize = 48 },
		EnterOffset = 700, -- px the pieces slide in from
		EnterSpring = { tension = 260, friction = 26 },
		SwapScale = 0.94, -- the card pops from this when the course changes
		SwapSpring = { tension = 500, friction = 20 },
		HoverScale = 1.05,
		PressedScale = 0.93,
		ButtonSpring = { tension = 500, friction = 22 },
	},
	Results = { -- results card (count-up timing: ResultsConfig.Timeline)
		DisplayOrder = 10, -- above the Curtain
		Margin = 40, -- px at 1080p, from the bottom edge
		Card = { Width = 840, Padding = 22, Gap = 10, TagSize = 24, TitleSize = 62, SectionGap = 18 },
		Stat = { Width = 360, IconSize = 32, LabelSize = 24, ValueSize = 90, SubHeight = 66, SubSize = 24, HeaderGap = 10 },
		DividerHeight = 140,
		ButtonWidth = 384,
		ButtonGap = 20,
		SecondaryTextSize = 40, -- CHANGE COURSE is long
		EnterOffset = 600, -- px the card rises from
		EnterSpring = { tension = 260, friction = 24 },
		Stamp = {
			Width = 240,
			Height = 50,
			TextSize = 34,
			Rotation = -6, -- degrees
			After = 1.0, -- seconds after its stat starts counting
			FromScale = 2.6, -- it slams down from this
			Spring = { tension = 560, friction = 20 },
			HitDelay = 0.07, -- seconds until it lands (the card shakes)
			OutlineThickness = 3,
		},
		Shake = { Speed = 900, Spring = { tension = 700, friction = 11 } }, -- px/s kick on the card when a stamp lands
	},
	Curtain = { -- black fade over the world (camera cuts, starting a run)
		DisplayOrder = 5,
		Color = Color3.fromRGB(0, 0, 0),
		Spring = { tension = 260, friction = 32 }, -- ~0.35 s, FlyoverConfig.CurtainTime
	},
	Bones = {
		Top = 40, -- px at 1080p, from the top of the screen
		Width = 520,
		TitleHeight = 30, -- "BONES BROKEN"
		CountHeight = 86, -- "143"
		PopupHeight = 44, -- "+3 LEFT HAND"
		BigPopupHeight = 60,
		Gap = 6,
		StrokeThickness = 3,
		Text = Color3.fromRGB(255, 255, 255),
		Stroke = Color3.fromRGB(20, 20, 26),
		Big = Color3.fromRGB(255, 70, 70), -- big breaks and the skull
		Stunt = Color3.fromRGB(255, 200, 30), -- stunt popups ("DOUBLE FLIP"), road-paint yellow
		Combo = { -- "x3 COMBO" under the counter, with a bar that drains as the combo runs out
			Height = 56,
			BarWidth = 0.55, -- share of the column
			BarHeight = 8,
			Bar = Color3.fromRGB(255, 200, 30),
			BarBack = Color3.fromRGB(20, 20, 26),
			Kick = 10, -- scale/s it jumps by when the count goes up
			Spring = { tension = 420, friction = 16 },
		},
		CountKick = 8, -- scale/s the counter jumps by on a break
		CountSpring = { tension = 400, friction = 18 },
		PopStart = 0.3, -- popup scale it grows from
		PopSpring = { tension = 500, friction = 20 },
		PopupHold = 1.4, -- seconds a popup stays before fading
		FadeSpring = { tension = 120, friction = 20 },
		FadeTime = 0.5, -- seconds the fade takes, then it's removed
	},
}

return DesignTokens
