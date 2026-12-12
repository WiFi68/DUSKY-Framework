--!strict
-- Modern Overhead Chat - shared configuration
-- Place this ModuleScript in ReplicatedStorage and name it ModernBubbleChatConfig.

local Config = {}

Config.Font = {
	-- Roblox's bundled Accanthis ADF Std family.
	-- Font.fromName uses the family asset name without spaces.
	FamilyName = "AccanthisADFStd",
	Weight = Enum.FontWeight.Regular,
	Style = Enum.FontStyle.Normal,
	Fallback = Enum.Font.GothamMedium,
	Size = 17,
}

Config.Appearance = {
	BackgroundTop = Color3.fromRGB(31, 33, 42),
	BackgroundBottom = Color3.fromRGB(12, 14, 19),
	TextColor = Color3.fromRGB(245, 245, 249),

	CornerRadius = 13,
	PaddingX = 17,
	PaddingY = 12,
	LineHeight = 23,

	MinWidth = 76,
	MaxWidth = 324,
	CanvasWidth = 360,
	CanvasPadding = 5,
	StackGap = 8,

	-- Messages sent close together form a connected visual group.
	ConnectedStackGap = 0,
	ConnectedOlderTextColor = Color3.fromRGB(199, 203, 213),
	ConnectedOlderBackgroundTransparency = 0.13,
	ConnectedOlderRimTransparency = 0.34,
	ConnectedOlderGlowTransparency = 0.92,
	ConnectedOlderShadowTransparency = 0.66,

	-- Small downward speech pointer, rendered behind the bubble card.
	TailSize = 16,
	TailVisibleDepth = 12,
	TailClipOverlap = 2, -- lets the tail sit cleanly over the body rim

	-- Space above the character's head, in studs.
	HeightAboveHead = 4.05,
	MaxDistance = 85,

	ShadowTransparency = 0.48,
	RimThickness = 1.35,
	GlowThickness = 4,
	RimTransparency = 0.12,
	GlowTransparency = 0.80,
}

Config.Animation = {
	-- The card rotates around its top-center anchor.
	SwingStartAngle = -48,
	SwingDuration = 0.38,
	SwingEasingStyle = Enum.EasingStyle.Back,
	SwingEasingDirection = Enum.EasingDirection.Out,

	-- Messages sent within this interval join the same visual stack.
	ConnectionWindow = 15.0, -- seconds between messages to remain in the same connected group

	-- Short messages keep a little elegance; long messages accelerate.
	LetterStagger = 0.007, -- maximum delay between graphemes
	LetterStaggerMin = 0.0042,
	LetterStaggerReductionPerGrapheme = 0.0000175,
	LetterDuration = 0.12,
	LetterStartOffset = 8,

	ExitDuration = 0.25,
	ExitAngle = 34,

	RimFadeDuration = 0.30,
	GlowFadeDuration = 0.42,

	-- Signature entrance: swing, rim sweep, and reveal run together.
	RimSweepDuration = 0.34,
	RevealPause = 0,

	-- Subtle idle breathing starts after the rim sweep.
	BreathingDuration = 2.8,
	BreathingGlowTransparency = 0.70,
	BreathingRimTransparency = 0.07,
}

Config.Limits = {
	MaxBubblesPerPlayer = 3,
	MaxDisplayGraphemes = 180,
	MaxLines = 8,
	MaxBubbleLifetime = 12.0,
	BaseBubbleLifetime = 10.0,
	LifetimePerGrapheme = 0.018,
	HeadWaitSeconds = 1.5,
}

Config.Identity = {
	Enabled = true,
	ShowUsername = false, -- optional username subtitle; disabled by default
	ShowTeamBadge = true,
	PlateWidth = 224,
	PlateHeight = 43,
	PlateCanvasHeight = 76,
	PlateHeightAboveHead = 2.55,
	PlateCornerRadius = 11,
	PlateBackgroundTop = Color3.fromRGB(27, 29, 37),
	PlateBackgroundBottom = Color3.fromRGB(12, 14, 19),
	PlateTextColor = Color3.fromRGB(246, 246, 250),
	SecondaryTextColor = Color3.fromRGB(153, 157, 170),
	PlateNameSize = 18,
	PlateMetaSize = 9,
	PlateRimThickness = 1.15,
	PlateGlowThickness = 3.5,
	TypingHeight = 24,
	TypingWidth = 62,
	TypingDotSize = 15,
	TypingDotDuration = 0.62,
	TypingDebounce = 0.40,
	TypingHeartbeat = 3.0, -- refresh the server timeout while the chat input remains focused
	TypingServerTimeout = 7.0,
	DistanceFadeStart = 45,
	DistanceFadeEnd = 75,
	DistanceFadeUpdateInterval = 0.15,
	SettingsButtonEnabled = true,
	Region = {
		Enabled = true,
		EnabledByDefault = false, -- region is opt-in
		CountryOnly = true,
	},
	Device = {
		Enabled = true,
	},
}

Config.Presence = {
	Enabled = true,
	AFKTimeout = 300, -- 5 minutes in published experiences
	StudioTestMode = true, -- automatically shortens the timer in Studio only
	StudioTestTimeout = 15, -- seconds; set StudioTestMode=false to test the real 5-minute timer
	PollInterval = 0.5,
	SleepyAttribute = "ModernIdentitySleepy",
	SpectralAttribute = "ModernIdentitySpectral",
	SpectralMaterial = Enum.Material.ForceField,
	SpectralOnWindowUnfocused = true,
	Zzz = {
		Width = 34,
		Height = 22,
		TextSize = 13,
		FloatPixels = 14,
		CycleDuration = 1.15,
		Stagger = 0.52,
	},
}

Config.Server = {
	-- This replicated attribute is set by the server, never by a client RemoteEvent.
	AccentAttribute = "ModernBubbleChatAccent",
	DeviceAttribute = "ModernIdentityDevice",
	RegionAttribute = "ModernIdentityRegion",
	ShowRegionAttribute = "ModernIdentityShowRegion",
	TypingAttribute = "ModernIdentityTyping",
	SleepyAttribute = "ModernIdentitySleepy",
	SpectralAttribute = "ModernIdentitySpectral",
	RemoteName = "ModernIdentityRemote",

	-- Optional server-authoritative overrides.
	-- Example:
	-- CustomAccentByUserId = {
	--     [123456789] = Color3.fromRGB(255, 105, 180),
	-- },
	CustomAccentByUserId = {},
}

return Config
