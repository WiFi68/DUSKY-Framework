--!strict
-- Managed by Dusky. This module is started by the Dusky bootstrap.
local Module = {}

function Module.Start(context: any)
	-- Modern Overhead Identity - server authority
	-- TextChatService remains the sole chat transport and filtering authority.
	-- This RemoteEvent carries only small metadata/status signals, never message text.

	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local TextChatService = game:GetService("TextChatService")
	local LocalizationService = game:GetService("LocalizationService")

	local DuskyFolder = ReplicatedStorage:WaitForChild("Dusky")
	local Shared = DuskyFolder:WaitForChild("Shared")
	local Config = require(Shared:WaitForChild("ModernBubbleChatConfig"))
	local ServerConfig = Config.Server
	local IdentityConfig = Config.Identity
	local PresenceConfig = Config.Presence

	local remote = ReplicatedStorage:FindFirstChild(ServerConfig.RemoteName)
	if remote and not remote:IsA("RemoteEvent") then
		remote:Destroy()
		remote = nil
	end
	if not remote then
		remote = Instance.new("RemoteEvent")
		remote.Name = ServerConfig.RemoteName
		remote.Parent = ReplicatedStorage
	end

	local lastRequest: {[Player]: {[string]: number}} = {}
	local typingTokens: {[Player]: number} = {}
	local regionTokens: {[Player]: number} = {}
	local typingStates: {[Player]: boolean} = {}
	local spectralRecords: {[Player]: any} = {}
	local characterConnections: {[Player]: {RBXScriptConnection}} = {}
	local setTyping: (Player, boolean) -> ()
	local restoreSpectral: (Player) -> ()

	local function disableDefaultOverheadBubbles()
		local bubbleConfiguration = TextChatService:WaitForChild("BubbleChatConfiguration", 10)
		if bubbleConfiguration and bubbleConfiguration:IsA("BubbleChatConfiguration") then
			bubbleConfiguration.Enabled = false
		else
			context:Warn("BubbleChatConfiguration not found; disable default bubbles in Studio if needed.")
		end
	end

	local function allowedRate(player: Player, action: string, interval: number): boolean
		local now = os.clock()
		local bucket = lastRequest[player]
		if not bucket then
			bucket = {}
			lastRequest[player] = bucket
		end
		local previous = bucket[action] or 0
		if now - previous < interval then
			return false
		end
		bucket[action] = now
		return true
	end


	local function applyForceFieldToPart(record, part: BasePart)
		if not record or not part or not part.Parent then
			return
		end
		if record.Original[part] == nil then
			record.Original[part] = {
				Material = part.Material,
				MaterialVariant = part.MaterialVariant,
			}
		end
		-- Keep Color and BrickColor untouched so each avatar retains its own palette.
		pcall(function()
			part.MaterialVariant = ""
			part.Material = PresenceConfig.SpectralMaterial
		end)
	end

	local function applySpectral(player: Player, character: Model)
		local existing = spectralRecords[player]
		if existing and existing.Character == character then
			return
		end
		if existing then
			restoreSpectral(player)
		end

		local record = {
			Character = character,
			Original = {},
			DescendantConnection = nil,
		}
		spectralRecords[player] = record

		record.DescendantConnection = character.DescendantAdded:Connect(function(descendant)
			if descendant:IsA("BasePart") and spectralRecords[player] == record then
				applyForceFieldToPart(record, descendant)
			end
		end)

		for _, descendant in ipairs(character:GetDescendants()) do
			if descendant:IsA("BasePart") then
				applyForceFieldToPart(record, descendant)
			end
		end
	end

	restoreSpectral = function(player: Player)
		local record = spectralRecords[player]
		if not record then
			return
		end
		spectralRecords[player] = nil
		if record.DescendantConnection then
			record.DescendantConnection:Disconnect()
		end

		for part, original in pairs(record.Original) do
			if part and part.Parent then
				pcall(function()
					part.Material = original.Material
					part.MaterialVariant = original.MaterialVariant
				end)
			end
		end
		table.clear(record.Original)
	end

	local function setSpectral(player: Player, isSpectral: boolean)
		local current = player:GetAttribute(ServerConfig.SpectralAttribute) == true
		if current == isSpectral then
			-- Recover gracefully if a character appeared just before the state packet.
			if isSpectral and player.Character and not spectralRecords[player] then
				applySpectral(player, player.Character)
			end
			return
		end
		player:SetAttribute(ServerConfig.SpectralAttribute, isSpectral)
		if isSpectral then
			local character = player.Character
			if character then
				applySpectral(player, character)
			end
		else
			restoreSpectral(player)
		end
	end

	local function setSleepy(player: Player, isSleepy: boolean)
		if player:GetAttribute(ServerConfig.SleepyAttribute) ~= isSleepy then
			player:SetAttribute(ServerConfig.SleepyAttribute, isSleepy)
		end
	end

	local function bindCharacterLifecycle(player: Player)
		local connections = {}
		table.insert(connections, player.CharacterAdded:Connect(function(character)
				if player:GetAttribute(ServerConfig.SpectralAttribute) == true then
					task.defer(function()
						if player.Parent == Players and player.Character == character then
							applySpectral(player, character)
						end
					end)
				end
			end))
		table.insert(connections, player.CharacterRemoving:Connect(function()
				restoreSpectral(player)
			end))
		characterConnections[player] = connections
	end

	local function applyAccent(player: Player)
		local override = ServerConfig.CustomAccentByUserId[player.UserId]
		if typeof(override) == "Color3" then
			player:SetAttribute(ServerConfig.AccentAttribute, override)
		else
			player:SetAttribute(ServerConfig.AccentAttribute, nil)
		end
	end

	local function armTypingTimeout(player: Player)
		typingTokens[player] = (typingTokens[player] or 0) + 1
		local token = typingTokens[player]
		task.delay(Config.Identity.TypingServerTimeout, function()
			if player.Parent == Players and typingTokens[player] == token then
				setTyping(player, false)
			end
		end)
	end

	setTyping = function(player: Player, isTyping: boolean)
		if typingStates[player] == isTyping then
			-- Repeated "true" packets are low-frequency heartbeats that keep a
			-- focused chat input from timing out during long messages.
			if isTyping then
				armTypingTimeout(player)
			end
			return
		end
		typingStates[player] = isTyping
		player:SetAttribute(ServerConfig.TypingAttribute, isTyping)
		if isTyping then
			armTypingTimeout(player)
		else
			typingTokens[player] = (typingTokens[player] or 0) + 1
		end
	end

	local function resolveRegion(player: Player)
		regionTokens[player] = (regionTokens[player] or 0) + 1
		local token = regionTokens[player]
		task.spawn(function()
			local success, result = pcall(function()
				return LocalizationService:GetCountryRegionForPlayerAsync(player)
			end)
			if player.Parent ~= Players or regionTokens[player] ~= token then
				return
			end
			if player:GetAttribute(ServerConfig.ShowRegionAttribute) ~= true then
				return
			end
			if success and typeof(result) == "string" and #result == 2 and result ~= "XX" then
				player:SetAttribute(ServerConfig.RegionAttribute, string.upper(result))
			else
				player:SetAttribute(ServerConfig.RegionAttribute, nil)
				context:Warn("Country lookup unavailable for " .. player.Name)
			end
		end)
	end

	local function onPlayerAdded(player: Player)
		applyAccent(player)
		player:SetAttribute(ServerConfig.DeviceAttribute, "Unknown")
		player:SetAttribute(ServerConfig.TypingAttribute, false)
		player:SetAttribute(ServerConfig.SleepyAttribute, false)
		player:SetAttribute(ServerConfig.SpectralAttribute, false)
		bindCharacterLifecycle(player)
		local shareRegion = IdentityConfig.Region.Enabled and IdentityConfig.Region.EnabledByDefault
		player:SetAttribute(ServerConfig.ShowRegionAttribute, shareRegion)
		player:SetAttribute(ServerConfig.RegionAttribute, nil)
		if shareRegion then
			resolveRegion(player)
		end
		if player.Character and player:GetAttribute(ServerConfig.SpectralAttribute) == true then
			applySpectral(player, player.Character)
		end
	end

	disableDefaultOverheadBubbles()

	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)

	-- Assign the cast to a local first. Starting a statement with a parenthesized
	-- type assertion is ambiguous to the Luau parser in this context.
	local remoteEvent = remote :: RemoteEvent
	remoteEvent.OnServerEvent:Connect(function(player: Player, action: any, value: any)
		if typeof(action) ~= "string" then
			return
		end

		if action == "Typing" then
			if typeof(value) ~= "boolean" or not allowedRate(player, "Typing", 0.04) then
				return
			end
			setTyping(player, value)
			return
		end

		if action == "Device" then
			if typeof(value) ~= "string" or not allowedRate(player, "Device", 0.20) then
				return
			end
			if value == "Desktop" or value == "Mobile" or value == "Controller" then
				player:SetAttribute(ServerConfig.DeviceAttribute, value)
			end
			return
		end

		if action == "Sleepy" then
			if typeof(value) ~= "boolean" or not allowedRate(player, "Sleepy", 0.05) then
				return
			end
			setSleepy(player, value)
			return
		end

		if action == "Spectral" then
			if typeof(value) ~= "boolean" then
				return
			end
			-- Focus can change quickly when switching windows; only distinct state
			-- transitions are processed, with a very small anti-spam interval.
			if player:GetAttribute(ServerConfig.SpectralAttribute) ~= value
				and not allowedRate(player, "Spectral", 0.05) then
				return
			end
			setSpectral(player, value)
			return
		end

		if action == "Region" then
			if typeof(value) ~= "boolean" or not IdentityConfig.Region.Enabled
				or not allowedRate(player, "Region", 0.65) then
				return
			end
			player:SetAttribute(ServerConfig.ShowRegionAttribute, value)
			if value then
				resolveRegion(player)
			else
				regionTokens[player] = (regionTokens[player] or 0) + 1
				player:SetAttribute(ServerConfig.RegionAttribute, nil)
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player] = nil
		typingTokens[player] = nil
		regionTokens[player] = nil
		typingStates[player] = nil
		restoreSpectral(player)
		local connections = characterConnections[player]
		if connections then
			for _, connection in ipairs(connections) do
				connection:Disconnect()
			end
			characterConnections[player] = nil
		end
	end)

	context:Log("Server authority initialized. Filtered TextChatService messages remain authoritative.")
end

return Module
