--!strict
-- DUSKY FOOTSTEPS
-- Client-side, marker-driven 3D footsteps for every replicated player character.
-- Add an animation event named "Footstep" with parameter "Left" or "Right".

local Module = {}

function Module.Start(context: any)
    local Players = game:GetService("Players")
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local Workspace = game:GetService("Workspace")
    local Debris = game:GetService("Debris")

    local duskyFolder = ReplicatedStorage:WaitForChild("Dusky")
    local shared = duskyFolder:WaitForChild("Shared")
    local frameworkConfig = require(shared:WaitForChild("DuskyConfig"))
    local config = frameworkConfig.Footsteps or {}

    if config.Enabled == false then
        context:Log("Footsteps are disabled in configuration.")
        return
    end

    -- Listen to common case variants of the marker name, since animation authors
    -- publish markers as both "Footstep" and "footstep" and marker signals are case-sensitive.
    local markerNames = { config.MarkerName or "Footstep" }
    local function addMarkerName(name: string)
        for _, existing in ipairs(markerNames) do
            if existing == name then
                return
            end
        end
        table.insert(markerNames, name)
    end
    addMarkerName(string.lower(markerNames[1]))
    addMarkerName(markerNames[1]:sub(1, 1):upper() .. markerNames[1]:sub(2))
    local soundBank = config.SoundBank or {}
    local random = Random.new()

    -- Build the material lookup from configuration so game creators can add custom groups.
    local MATERIAL_TO_SURFACE: {[string]: string} = {}
    for surfaceName, materialNames in pairs(config.MaterialGroups or {}) do
        if typeof(materialNames) == "table" then
            for _, materialName in ipairs(materialNames) do
                if typeof(materialName) == "string" then
                    MATERIAL_TO_SURFACE[materialName] = string.lower(tostring(surfaceName))
                end
            end
        end
    end

    local FOOT_CANDIDATES = {
        Left = { "LeftFoot", "Left Leg", "LeftLowerLeg" },
        Right = { "RightFoot", "Right Leg", "RightLowerLeg" },
    }

    local function normalizeSoundId(value: any): string?
        if typeof(value) == "number" then
            if value <= 0 then
                return nil
            end
            return "rbxassetid://" .. tostring(math.floor(value))
        end

        if typeof(value) ~= "string" then
            return nil
        end

        local trimmed = string.gsub(value, "^%s*(.-)%s*$", "%1")
        if trimmed == "" then
            return nil
        end

        if string.match(trimmed, "^%d+$") then
            return "rbxassetid://" .. trimmed
        end

        if string.find(trimmed, "REPLACE", 1, true) then
            return nil
        end

        return trimmed
    end

    local validSoundCount = 0
    local normalizedBank: {[string]: {string}} = {}
    for surfaceName, entries in pairs(soundBank) do
        local normalized: {string} = {}
        if typeof(entries) == "table" then
            for _, entry in ipairs(entries) do
                local id = normalizeSoundId(entry)
                if id then
                    table.insert(normalized, id)
                end
            end
        end
        normalizedBank[string.lower(tostring(surfaceName))] = normalized
        validSoundCount += #normalized
    end

    if validSoundCount == 0 then
        context:Warn(
            "Footsteps module is installed, but SoundBank has no audio IDs yet. "
                .. "Add licensed/uploaded IDs under DuskyConfig.Footsteps.SoundBank, "
                .. "then restart the playtest."
        )
        return
    end

    local playerStates: {[Player]: any} = {}
    local playerConnections: {[Player]: {RBXScriptConnection}} = {}

    local function disconnect(connection: RBXScriptConnection?)
        if connection and connection.Connected then
            connection:Disconnect()
        end
    end

    local function cleanupTrack(state: any, track: AnimationTrack)
        local trackData = state.TrackConnections[track]
        if not trackData then
            return
        end

        for _, connection in ipairs(trackData.Markers or {}) do
            disconnect(connection)
        end
        disconnect(trackData.Stopped)
        state.TrackConnections[track] = nil
    end

    local function cleanupCharacter(player: Player)
        local state = playerStates[player]
        if not state then
            return
        end

        state.Destroyed = true
        disconnect(state.AnimationPlayed)

        local tracksToClean = {}
        for track in pairs(state.TrackConnections) do
            table.insert(tracksToClean, track)
        end
        for _, track in ipairs(tracksToClean) do
            cleanupTrack(state, track)
        end

        for _, sound in ipairs(state.ActiveSounds) do
            if sound and sound.Parent then
                sound:Stop()
                sound:Destroy()
            end
        end
        table.clear(state.ActiveSounds)

        for _, attachment in pairs(state.AudioAttachments) do
            if attachment and attachment.Parent then
                attachment:Destroy()
            end
        end
        table.clear(state.AudioAttachments)

        if playerStates[player] == state then
            playerStates[player] = nil
        end
    end

    local function resolveFootSide(state: any, parameter: string?): string
        local value = string.lower(parameter or "")
        if string.find(value, "left", 1, true) or value == "l" then
            state.NextFallbackFoot = "Right"
            return "Left"
        end
        if string.find(value, "right", 1, true) or value == "r" then
            state.NextFallbackFoot = "Left"
            return "Right"
        end

        local side = state.NextFallbackFoot
        state.NextFallbackFoot = if side == "Left" then "Right" else "Left"
        return side
    end

    local function findFootPart(character: Model, side: string): BasePart?
        for _, partName in ipairs(FOOT_CANDIDATES[side]) do
            local candidate = character:FindFirstChild(partName)
            if candidate and candidate:IsA("BasePart") then
                return candidate
            end
        end
        local root = character:FindFirstChild("HumanoidRootPart")
        if root and root:IsA("BasePart") then
            return root
        end
        return nil
    end

    local function getAudioAttachment(state: any, foot: BasePart): Attachment
        local existing = state.AudioAttachments[foot]
        if existing and existing.Parent == foot then
            return existing
        end

        local attachment = Instance.new("Attachment")
        attachment.Name = "DuskyFootstepEmitter"
        attachment.Position = Vector3.zero
        attachment.Parent = foot
        state.AudioAttachments[foot] = attachment
        return attachment
    end

    local function getSurfaceName(result: RaycastResult): string
        local hitInstance = result.Instance
        if hitInstance and hitInstance:IsA("BasePart") then
            local override = hitInstance:GetAttribute(config.SurfaceAttributeName or "DuskyFootstepSurface")
            if typeof(override) == "string" and override ~= "" then
                local normalizedOverride = string.lower(override)
                if normalizedBank[normalizedOverride] ~= nil then
                    return normalizedOverride
                end
            end
        end

        return string.lower(MATERIAL_TO_SURFACE[result.Material.Name] or "Default")
    end

    local function chooseSound(surfaceName: string, state: any): string?
        local entries = normalizedBank[surfaceName]
        if not entries or #entries == 0 then
            entries = normalizedBank.default
        end
        if not entries or #entries == 0 then
            return nil
        end

        local selectedIndex = random:NextInteger(1, #entries)
        local lastIndex = state.LastVariant[surfaceName]
        if #entries > 1 and selectedIndex == lastIndex then
            selectedIndex = (selectedIndex % #entries) + 1
        end
        state.LastVariant[surfaceName] = selectedIndex
        return entries[selectedIndex]
    end

    local function isCharacterInValidMovementState(state: any): boolean
        if state.Destroyed or not state.Humanoid.Parent or state.Humanoid.Health <= 0 then
            return false
        end

        local humanoidState = state.Humanoid:GetState()
        if humanoidState == Enum.HumanoidStateType.Jumping
            or humanoidState == Enum.HumanoidStateType.Freefall
            or humanoidState == Enum.HumanoidStateType.Swimming
            or humanoidState == Enum.HumanoidStateType.Climbing
            or humanoidState == Enum.HumanoidStateType.Seated
            or humanoidState == Enum.HumanoidStateType.Dead then
            return false
        end

        local root = state.RootPart
        if not root or not root.Parent then
            return false
        end

        local velocity = root.AssemblyLinearVelocity
        local horizontalSpeed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
        local hasInput = state.Humanoid.MoveDirection.Magnitude > 0.05
        if horizontalSpeed < (config.MinimumHorizontalSpeed or 1.0) and not hasInput then
            return false
        end

        return true
    end

    local function playFootstep(state: any, parameter: string?)
        if not isCharacterInValidMovementState(state) then
            return
        end

        local now = os.clock()
        local minimumInterval = config.MinimumStepInterval or 0.09
        if now - state.LastStepAt < minimumInterval then
            return
        end

        local side = resolveFootSide(state, parameter)
        local foot = findFootPart(state.Character, side)
        if not foot then
            return
        end

        local rayParams = RaycastParams.new()
        rayParams.FilterType = Enum.RaycastFilterType.Exclude
        rayParams.FilterDescendantsInstances = { state.Character }
        rayParams.IgnoreWater = false
        rayParams.RespectCanCollide = config.RespectCanCollide == true

        local rayOrigin = foot.Position + Vector3.new(0, config.RaycastUpOffset or 0.35, 0)
        local rayDirection = Vector3.new(0, -(config.RaycastDownDistance or 2.5), 0)
        local result = Workspace:Raycast(rayOrigin, rayDirection, rayParams)
        if not result then
            return
        end

        if result.Distance > (config.MaximumGroundDistance or 1.65) then
            return
        end

        local surfaceName = getSurfaceName(result)
        local soundId = chooseSound(surfaceName, state)
        if not soundId then
            return
        end

        state.LastStepAt = now

        local audioAttachment = getAudioAttachment(state, foot)
        local soundConfig = config.Audio or {}
        local baseVolume = soundConfig.Volume or 0.55
        local pitchMinimum = soundConfig.PlaybackSpeedMinimum or 0.96
        local pitchMaximum = soundConfig.PlaybackSpeedMaximum or 1.04
        local volumeVariation = soundConfig.VolumeVariation or 0.08
        local speedVariation = soundConfig.SpeedVolumeMultiplier or 0.28

        local velocity = state.RootPart.AssemblyLinearVelocity
        local horizontalSpeed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
        local referenceSpeed = math.max(state.Humanoid.WalkSpeed, 8)
        local speedScale = math.clamp(0.75 + (horizontalSpeed / referenceSpeed) * speedVariation, 0.65, 1.3)
        local variedVolume = baseVolume * speedScale * random:NextNumber(1 - volumeVariation, 1 + volumeVariation)

        local sound = Instance.new("Sound")
        sound.Name = "DuskyFootstep_" .. surfaceName
        sound.SoundId = soundId
        sound.Volume = math.clamp(variedVolume, 0, 2)
        sound.PlaybackSpeed = random:NextNumber(pitchMinimum, pitchMaximum)
        sound.RollOffMode = Enum.RollOffMode.InverseTapered
        sound.RollOffMinDistance = soundConfig.RollOffMinDistance or 4
        sound.RollOffMaxDistance = soundConfig.RollOffMaxDistance or 38
        sound.Parent = audioAttachment

        table.insert(state.ActiveSounds, sound)
        local maxConcurrent = config.MaximumConcurrentSoundsPerCharacter or 8
        while #state.ActiveSounds > maxConcurrent do
            local oldest = table.remove(state.ActiveSounds, 1)
            if oldest and oldest.Parent then
                oldest:Stop()
                oldest:Destroy()
            end
        end

        sound.Ended:Connect(function()
            for index = #state.ActiveSounds, 1, -1 do
                if state.ActiveSounds[index] == sound then
                    table.remove(state.ActiveSounds, index)
                    break
                end
            end
            if sound.Parent then
                sound:Destroy()
            end
        end)

        Debris:AddItem(sound, soundConfig.CleanupAfterSeconds or 8)
        sound:Play()

        if config.DebugMarkers == true then
            context:Log(('%s footstep on %s (%s)'):format(state.Player.Name, surfaceName, result.Material.Name))
        end
    end

    local function bindTrack(state: any, track: AnimationTrack)
        if state.Destroyed or state.TrackConnections[track] then
            return
        end

        local markerConnections = {}
        for _, markerName in ipairs(markerNames) do
            table.insert(markerConnections, context:Connect(
                track:GetMarkerReachedSignal(markerName),
                "Marker_" .. markerName,
                function(parameter: string)
                    playFootstep(state, parameter)
                end
            ))
        end

        local stoppedConnection = track.Stopped:Connect(function()
            cleanupTrack(state, track)
        end)

        state.TrackConnections[track] = {
            Markers = markerConnections,
            Stopped = stoppedConnection,
        }
    end

    local function attachCharacter(player: Player, character: Model)
        cleanupCharacter(player)

        local humanoid = character:WaitForChild("Humanoid", config.CharacterWaitTimeout or 10)
        if not humanoid or not humanoid:IsA("Humanoid") then
            context:Warn("No Humanoid found for " .. player.Name .. "; footsteps skipped for this character.")
            return
        end

        local animator = humanoid:FindFirstChildOfClass("Animator")
            or humanoid:WaitForChild("Animator", config.CharacterWaitTimeout or 10)
        if not animator or not animator:IsA("Animator") then
            context:Warn("No Animator found for " .. player.Name .. "; footsteps require an Animator.")
            return
        end

        if player.Character ~= character then
            return
        end

        local root = character:FindFirstChild("HumanoidRootPart")
        if not root or not root:IsA("BasePart") then
            root = character:WaitForChild("HumanoidRootPart", config.CharacterWaitTimeout or 10)
        end
        if not root or not root:IsA("BasePart") then
            context:Warn("No HumanoidRootPart found for " .. player.Name .. "; footsteps skipped.")
            return
        end

        if player.Character ~= character or not character.Parent then
            return
        end

        local state = {
            Player = player,
            Character = character,
            Humanoid = humanoid,
            Animator = animator,
            RootPart = root,
            Destroyed = false,
            LastStepAt = 0,
            NextFallbackFoot = "Left",
            TrackConnections = {},
            AudioAttachments = {},
            ActiveSounds = {},
            LastVariant = {},
        }
        playerStates[player] = state

        state.AnimationPlayed = context:Connect(
            animator.AnimationPlayed,
            "AnimationPlayed_" .. player.Name,
            function(track: AnimationTrack)
                bindTrack(state, track)
            end
        )

        -- Bind tracks already playing when this character finished initializing.
        for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
            bindTrack(state, track)
        end
    end

    local function watchPlayer(player: Player)
        if playerConnections[player] then
            for _, connection in ipairs(playerConnections[player]) do
                disconnect(connection)
            end
        end

        local connections = {}
        playerConnections[player] = connections

        table.insert(
            connections,
            context:Connect(
                player.CharacterAdded,
                "CharacterAdded_" .. player.Name,
                function(character: Model)
                    context:Spawn("AttachCharacter_" .. player.Name, function()
                        attachCharacter(player, character)
                    end)
                end
            )
        )

        table.insert(
            connections,
            context:Connect(
                player.CharacterRemoving,
                "CharacterRemoving_" .. player.Name,
                function()
                    cleanupCharacter(player)
                end
            )
        )

        local existingCharacter = player.Character
        if existingCharacter then
            context:Spawn("AttachExistingCharacter_" .. player.Name, function()
                attachCharacter(player, existingCharacter)
            end)
        end
    end

    for _, player in ipairs(Players:GetPlayers()) do
        watchPlayer(player)
    end

    context:Connect(Players.PlayerAdded, "PlayerAdded", watchPlayer)
    context:Connect(Players.PlayerRemoving, "PlayerRemoving", function(player: Player)
        cleanupCharacter(player)
        local connections = playerConnections[player]
        if connections then
            for _, connection in ipairs(connections) do
                disconnect(connection)
            end
        end
        playerConnections[player] = nil
    end)

    context:Log(
        ("Marker-driven footsteps initialized. Markers='%s', sound variants configured=%d."):format(
            table.concat(markerNames, "/"),
            validSoundCount
        )
    )
end

return Module
