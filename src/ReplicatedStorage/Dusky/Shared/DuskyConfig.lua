--!strict
-- DUSKY framework configuration.

local RunService = game:GetService("RunService")
-- Add new client/server ModuleScripts to the corresponding bootstrap manifest.

local Config = {
    Name = "DUSKY",
    Version = "1.2.0",
    DebugMode = false,

    Branding = {
        -- Both bootstraps read this shared branding definition.
        -- Studio displays the ASCII cat; published games use a compact text banner.
        -- DUSKY CAT BANNER v1
        Banner = "\n" .. [=[
    /\_/\
   ( o.o )
    > ^ <
   /|   |\
  (_|   |_)
  
  D U S K Y
]=],
    },

    Diagnostics = {
        Enabled = true,
        CaptureRuntimeErrors = true,
        ShowTracebacks = false,
        PrintBanner = true,
        PrintSummary = true,
    },

    Modules = {
        OverheadIdentity = true,
        Footsteps = true,
        TextEngine = true,
        Dialogue = true,
        Notifications = true,
    },

    -- Marker-driven footsteps. Add your own uploaded/licensed audio IDs below.
    -- Leave a surface array empty to fall back to Default (or remain silent).
    Footsteps = {
        Enabled = true,
        MarkerName = "Footstep",
        SurfaceAttributeName = "DuskyFootstepSurface",
        DebugMarkers = false,

        CharacterWaitTimeout = 10,
        MinimumHorizontalSpeed = 1.0,
        MinimumStepInterval = 0.09,
        RaycastUpOffset = 0.35,
        RaycastDownDistance = 2.5,
        MaximumGroundDistance = 1.65,
        RespectCanCollide = true,
        MaximumConcurrentSoundsPerCharacter = 8,

        Audio = {
            Volume = 0.55,
            VolumeVariation = 0.08,
            SpeedVolumeMultiplier = 0.28,
            PlaybackSpeedMinimum = 0.96,
            PlaybackSpeedMaximum = 1.04,
            RollOffMinDistance = 4,
            RollOffMaxDistance = 38,
            CleanupAfterSeconds = 8,
        },

        -- A marker parameter can also be used to select the foot:
        -- Footstep / Left and Footstep / Right. If omitted, sides alternate.
        MaterialGroups = {
            Concrete = { "Concrete", "Asphalt", "Brick", "Pavement", "Cobblestone" },
            Grass = { "Grass", "LeafyGrass" },
            Wood = { "Wood", "WoodPlanks" },
            Metal = { "Metal", "DiamondPlate", "CorrodedMetal", "Foil" },
            Sand = { "Sand" },
            Snow = { "Snow" },
            Ice = { "Ice", "Glacier" },
            Stone = { "Rock", "Slate", "Granite", "Marble", "Limestone", "Sandstone", "Basalt", "CrackedLava" },
            Dirt = { "Ground", "Mud" },
            Fabric = { "Fabric" },
            Carpet = { "Carpet" },
            Glass = { "Glass" },
            Water = { "Water" },
        },

        -- Paste IDs as numbers or strings such as "rbxassetid://123456789".
        -- Use 3-8 different recordings per surface for a natural, non-repeating result.
        -- These arrays contain Roblox asset IDs; verify asset permissions before reuse.
        SoundBank = {
            -- Fallback surface (used when a material has no dedicated group)
            Default = {
                87061775498714, -- Concrete Footstep (IDogeffI)
                112000835797556, -- Black Laboratory concrete 7
                104345504554799, -- Black Laboratory concrete 1
                70639393862430, -- Black Laboratory concrete 2
                96955798612091, -- Black Laboratory concrete 4
                78982375383648, -- Black Laboratory concrete 6
            },
            Concrete = {
                104345504554799, -- Black Laboratory concrete 1
                70639393862430, -- Black Laboratory concrete 2
                108290664490396, -- Black Laboratory concrete 3
                96955798612091, -- Black Laboratory concrete 4
                120195545352847, -- Black Laboratory concrete 5
                78982375383648, -- Black Laboratory concrete 6
            },
            Grass = {
                73076319380473, -- Black Laboratory grass 1
                112985133441607, -- Black Laboratory grass 2
                115438917666178, -- Black Laboratory grass 3
                100787344013219, -- Black Laboratory grass 4
                92061301674605, -- Black Laboratory grass 5
                92614595247225, -- Black Laboratory grass 7
            },
            Wood = {
                136507037003210, -- Black Laboratory wood plank 1
                95897689644876, -- Black Laboratory wood plank 2
                86757586209661, -- Black Laboratory wood plank 3
                85890435849962, -- Black Laboratory wood plank 4
                102979601052590, -- Black Laboratory wood plank 5
                137526436035209, -- Black Laboratory wood 5
            },
            Metal = {
                114246762368685, -- Black Laboratory metal 3
                132729689652587, -- Black Laboratory metal 4
                113703432248314, -- Black Laboratory metal 6
                139723537411614, -- SCP:CB Metal Footstep 8 (CC BY-SA 3.0)
                131518389717524, -- SCP:CB Metal Footstep 7 (CC BY-SA 3.0)
            },
            Sand = {
                98912102275037, -- Sand Footstep
                75761627743979, -- Black Laboratory sand 3
                138625015049881, -- Black Laboratory sand 4
                129660775769813, -- Black Laboratory sand 5
                133266114465637, -- Black Laboratory sand 7
            },
            Snow = {
                96692894596329, -- Snow Footstep 1
                128551000876862, -- Snow Footstep 2
                104023118530628, -- Snow Footstep 3
                75297687214064, -- Snow Footstep 4
                123155171379155, -- Snow Footstep 5
            },
            Ice = {
                107494638156040, -- Ice Footstep
                110543611091180, -- ice footstep 1
                83162631966899, -- ice footstep 2
                111579876699567, -- ice footstep 3
                72297337649619, -- ice footstep 4
            },
            Stone = {
                133325104274958, -- Stone Footstep 1 (SFX)
                93803555891980, -- Stone Footstep 2 (SFX)
                85682518019906, -- Stone Footstep 3 (SFX)
                80346333847986, -- Stone Footstep 4 (SFX)
                140594308250996, -- Stone Footstep 5 (SFX)
                82615619091463, -- Stone Footstep 6 (SFX)
            },
            Dirt = {
                82405282985167, -- Black Laboratory dirt 2
                76097549017072, -- Black Laboratory dirt 4
                103802567297371, -- Black Laboratory dirt 5
                83191980763392, -- Black Laboratory dirt 6
                135486775506797, -- Black Laboratory dirt 7
            },
            Fabric = {
                109391600582368, -- fabric footstep 1
                73354763757893, -- fabric footstep 2
                84698033467698, -- fabric footstep 3
                74522335342989, -- fabric footstep 4
                121968170493575, -- footstep_fabric
            },
            Carpet = {
                91882016473062, -- Carpet Footstep 1
                111131620367547, -- Carpet Footstep 2
                73343053773763, -- Carpet Footstep 3
                123224557798023, -- Carpet Footstep 4
                92103616531947, -- Carpet Footstep 5
                77619756895899, -- Carpet Footstep 7
            },
            Glass = {
                122856484413294, -- Glass Footstep 1
                103187868441325, -- Glass Footstep 2
                91565595598204, -- Glass Footstep 3
                133734219918156, -- Footstep (glass)
            },
            Water = {
                127535679679925, -- Water Footstep 1
                131880769929031, -- Water Footstep 2
                96891952448950, -- Water Footstep 3
                103863982209862, -- footstep_water 1
                115018079861770, -- footstep_water 2
                95647321550529, -- footstep_water 3
            },
        },
    },
    -- Reusable client-side text playback.
    TextEngine = {
        DefaultCharacterDelay = 0.025,
    },


    -- Client-side dialogue flow and runtime-generated presentation.
    Dialogue = {
        Enabled = true,
        DefaultCharacterDelay = 0.025,
        AllowSkip = true,
        DimBackground = true,
    },

    -- Client-side toast notifications and Studio-only preview panel.
    Notifications = {
        Enabled = true,
        DefaultDuration = 4.5,
        MaxVisible = 4,
        MaxQueued = 12,
        MaxMessageCharacters = 180,
        DeveloperPanel = {
            Enabled = true,
            StudioOnly = true,
            ToggleKey = "F7",
        },
    },

}

-- The in-game F9 console renders with a proportional font, so the FIGlet
-- wordmark only aligns in Studio's output window. Live games get a
-- compact banner whose single-line segments cannot be misaligned.
if not RunService:IsStudio() then
    Config.Branding.Banner = "\n"
        .. "═══════════════════════════════\n"
        .. "  DUSKY  ·  v" .. Config.Version .. "\n"
        .. "═══════════════════════════════"
end

return Config
