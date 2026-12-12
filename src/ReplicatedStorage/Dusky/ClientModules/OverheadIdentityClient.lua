--!strict
-- Managed by Dusky. This module is started by the Dusky bootstrap.
local Module = {}

function Module.Start(context: any)
	-- Modern Overhead Chat - client renderer
	-- Place this LocalScript in StarterPlayer > StarterPlayerScripts.
	--
	-- Messages are read from TextChatService.MessageReceived. TextChatMessage.Text
	-- is the filtered text delivered to this client. This script only renders it.

	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local TextChatService = game:GetService("TextChatService")
	local TextService = game:GetService("TextService")
	local TweenService = game:GetService("TweenService")
	local UserInputService = game:GetService("UserInputService")
	local RunService = game:GetService("RunService")

	local LocalPlayer = Players.LocalPlayer
	local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
	local DuskyFolder = ReplicatedStorage:WaitForChild("Dusky")
	local Shared = DuskyFolder:WaitForChild("Shared")
	local Config = require(Shared:WaitForChild("ModernBubbleChatConfig"))

	local Appearance = Config.Appearance
	local Animation = Config.Animation
	local Limits = Config.Limits
	local IdentityConfig = Config.Identity
	local PresenceConfig = Config.Presence

	-- The server creates this RemoteEvent during startup. Use a bounded wait so a
	-- server-side startup error produces a useful message instead of an endless yield.
	local remoteInstance = ReplicatedStorage:WaitForChild(Config.Server.RemoteName, 15)
	if not remoteInstance or not remoteInstance:IsA("RemoteEvent") then
		error(
			("[ModernBubbleChat] Missing RemoteEvent '%s'. Check ModernBubbleChatServer for startup errors.")
				:format(Config.Server.RemoteName)
		)
	end
	local Remote = remoteInstance :: RemoteEvent

	-- Resolve Accanthis once. If the family cannot be resolved on this client,
	-- use the configured Enum.Font fallback instead.
	local FONT_FACE: Font
	local fontLoaded, resolvedFont = pcall(function()
		return Font.fromName(
			Config.Font.FamilyName,
			Config.Font.Weight,
			Config.Font.Style
		)
	end)

	if fontLoaded then
		FONT_FACE = resolvedFont
	else
		FONT_FACE = Font.fromEnum(Config.Font.Fallback)
		context:Warn("Accanthis could not be resolved; using the fallback font.")
	end

	-- Roblox's default name-color palette, used when a player is not on a Team.
	local NAME_COLORS = {
		BrickColor.new("Bright red").Color,
		BrickColor.new("Bright blue").Color,
		BrickColor.new("Earth green").Color,
		BrickColor.new("Bright violet").Color,
		BrickColor.new("Bright orange").Color,
		BrickColor.new("Bright yellow").Color,
		BrickColor.new("Light reddish violet").Color,
		BrickColor.new("Brick yellow").Color,
	}

	local layers: {[Player]: any} = {}
	local identityLayers: {[Player]: any} = {}
	local playerConnections: {[Player]: {RBXScriptConnection}} = {}
	local glyphWidthCache: {[string]: number} = {}

	local function getUsernameColor(username: string): Color3
		local value = 0
		local length = #username

		for index = 1, length do
			local charValue = string.byte(string.sub(username, index, index))
			local reverseIndex = length - index + 1

			if length % 2 == 1 then
				reverseIndex -= 1
			end

			if reverseIndex % 4 >= 2 then
				charValue = -charValue
			end

			value += charValue
		end

		return NAME_COLORS[(value % #NAME_COLORS) + 1]
	end

	local function getAccentColor(player: Player): Color3
		local customAccent = player:GetAttribute(Config.Server.AccentAttribute)

		if typeof(customAccent) == "Color3" then
			return customAccent
		end

		if player.Team then
			return player.Team.TeamColor.Color
		end

		return getUsernameColor(player.Name)
	end

	local function getGraphemes(text: string): {string}
		local result = {}

		if utf8.graphemes then
			local success = pcall(function()
				for firstByte, lastByte in utf8.graphemes(text) do
					table.insert(result, string.sub(text, firstByte, lastByte))
				end
			end)

			if success then
				return result
			end

			table.clear(result)
		end

		local success = pcall(function()
			for _, codepoint in utf8.codes(text) do
				table.insert(result, utf8.char(codepoint))
			end
		end)

		if success then
			return result
		end

		-- Defensive fallback for malformed UTF-8; TextChatService normally supplies
		-- valid filtered text, so this branch should be unusual.
		for index = 1, #text do
			table.insert(result, string.sub(text, index, index))
		end

		return result
	end

	local function limitDisplayText(text: string): string
		local graphemes = getGraphemes(text)
		local maximum = Limits.MaxDisplayGraphemes

		if #graphemes <= maximum then
			return text
		end

		local clipped = {}
		for index = 1, math.max(1, maximum - 1) do
			table.insert(clipped, graphemes[index])
		end
		table.insert(clipped, "…")

		return table.concat(clipped)
	end

	local function fallbackGlyphWidth(glyph: string): number
		if glyph == " " then
			return math.max(4, math.ceil(Config.Font.Size * 0.34))
		end

		if glyph == "\t" then
			return math.ceil(Config.Font.Size * 1.35)
		end

		return math.max(5, math.ceil(Config.Font.Size * 0.58))
	end

	local function measureGlyph(glyph: string): number
		local cached = glyphWidthCache[glyph]
		if cached then
			return cached
		end

		local params = Instance.new("GetTextBoundsParams")
		params.Text = glyph
		params.Font = FONT_FACE
		params.Size = Config.Font.Size
		params.Width = 512
		params.RichText = false

		local success, bounds = pcall(function()
			return TextService:GetTextBoundsAsync(params)
		end)

		params:Destroy()

		local width
		if success then
			width = math.max(3, math.ceil(bounds.X + 0.5))
		else
			width = fallbackGlyphWidth(glyph)
		end

		glyphWidthCache[glyph] = width
		return width
	end

	local function layoutMessage(text: string)
		local glyphs = getGraphemes(text)
		local positionedGlyphs = {}
		local lineWidths = {}

		local maxTextWidth = Appearance.MaxWidth - Appearance.PaddingX * 2
		local currentX = 0
		local currentLine = 1
		local widestLine = 0
		local truncatedByLines = false

		for _, glyph in ipairs(glyphs) do
			if glyph == "\n" then
				lineWidths[currentLine] = currentX
				widestLine = math.max(widestLine, currentX)
				currentLine += 1
				currentX = 0
			else
				local width = measureGlyph(glyph)
				if glyph == "\t" then
					width *= 3
				end

				local isSpace = glyph == " " or glyph == "\t"
				if currentX > 0 and currentX + width > maxTextWidth then
					lineWidths[currentLine] = currentX
					widestLine = math.max(widestLine, currentX)
					currentLine += 1
					currentX = 0

					if isSpace then
						continue
					end
				end

				if currentLine > Limits.MaxLines then
					truncatedByLines = true
					break
				end

				table.insert(positionedGlyphs, {
					Text = glyph,
					X = currentX,
					Y = (currentLine - 1) * Appearance.LineHeight,
					Line = currentLine,
					Width = width,
				})

				currentX += width
			end

			if currentLine > Limits.MaxLines then
				truncatedByLines = true
				break
			end
		end

		lineWidths[currentLine] = math.max(lineWidths[currentLine] or 0, currentX)
		widestLine = math.max(widestLine, currentX)

		if truncatedByLines and #positionedGlyphs > 0 then
			-- The visual line limit is a final safety cap. The source message remains
			-- untouched in TextChatService.
			local last = positionedGlyphs[#positionedGlyphs]
			if last.Text ~= "…" then
				local ellipsisWidth = measureGlyph("…")
				table.insert(positionedGlyphs, {
					Text = "…",
					X = math.min(last.X + last.Width, maxTextWidth - ellipsisWidth),
					Y = last.Y,
					Line = last.Line,
					Width = ellipsisWidth,
				})
				lineWidths[last.Line] = math.max(
					lineWidths[last.Line] or 0,
					positionedGlyphs[#positionedGlyphs].X + ellipsisWidth
				)
			end
		end

		local lineCount = math.clamp(currentLine, 1, Limits.MaxLines)
		local bubbleWidth = math.clamp(
			math.ceil(widestLine + Appearance.PaddingX * 2),
			Appearance.MinWidth,
			Appearance.MaxWidth
		)
		local bubbleHeight = Appearance.PaddingY * 2 + lineCount * Appearance.LineHeight

		-- Center every line inside the rendered card. This matters most for a
		-- one-character message: the minimum bubble width otherwise leaves it
		-- visibly stranded on the left. Centering also balances short final lines.
		local visibleCardWidth = bubbleWidth - 8
		for _, glyph in ipairs(positionedGlyphs) do
			local lineWidth = lineWidths[glyph.Line] or widestLine
			local centerOffset = math.max(0, math.floor((visibleCardWidth - lineWidth) / 2))
			glyph.X += centerOffset
		end

		-- The card is slightly shorter than the layout slot. Center the text block
		-- in the visible card so one-line messages do not sit low.
		local visibleCardHeight = bubbleHeight - 8
		local textBlockHeight = lineCount * Appearance.LineHeight + 5
		local textStartY = math.max(0, math.floor(
			(visibleCardHeight - textBlockHeight) / 2
		))

		for _, glyph in ipairs(positionedGlyphs) do
			glyph.Y += textStartY
		end

		return positionedGlyphs, bubbleWidth, bubbleHeight
	end

	local function updateLayerAccent(state)
		if not state.Alive then
			return
		end

		local accent = getAccentColor(state.Player)
		for _, group in ipairs(state.Groups) do
			if group.PanelStroke and group.PanelStroke.Parent then
				group.PanelStroke.Color = accent
			end
			if group.PanelGlow and group.PanelGlow.Parent then
				group.PanelGlow.Color = accent
			end
			if group.PanelSweepGradient then
				group.PanelSweepGradient.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, accent),
					ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
					ColorSequenceKeypoint.new(1, accent),
				})
			end
		end
		for _, bubble in ipairs(state.Bubbles) do
			if bubble.Rim and bubble.Rim.Parent then
				bubble.Rim.Color = accent
			end
			if bubble.Glow and bubble.Glow.Parent then
				bubble.Glow.Color = accent
			end
			if bubble.TailRim and bubble.TailRim.Parent then
				bubble.TailRim.Color = accent
			end
			if bubble.TailGlow and bubble.TailGlow.Parent then
				bubble.TailGlow.Color = accent
			end
			if bubble.RimRunner and bubble.RimRunner.Parent then
				bubble.RimRunner.Color = accent
			end
			if bubble.RimRunnerGradient then
				bubble.RimRunnerGradient.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, accent),
					ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
					ColorSequenceKeypoint.new(1, accent),
				})
			end
		end
	end

	local function destroyLayer(state)
		if not state or not state.Alive then
			return
		end

		state.Alive = false

		for _, connection in ipairs(state.Connections) do
			connection:Disconnect()
		end

		if layers[state.Player] == state then
			layers[state.Player] = nil
		end

		if state.Billboard then
			state.Billboard:Destroy()
		end
	end

	local function refreshLayer(state)
		if not state.Alive then
			return
		end

		if #state.Bubbles == 0 then
			destroyLayer(state)
			return
		end

		local totalHeight = Appearance.CanvasPadding * 2
		for groupIndex, group in ipairs(state.Groups) do
			group.Frame.LayoutOrder = groupIndex

			local groupHeight = 0
			local panelHeight = 0
			local groupWidth = 0
			for bubbleIndex, bubble in ipairs(group.Bubbles) do
				bubble.Slot.LayoutOrder = bubbleIndex
				groupHeight += bubble.Height -- includes the newest bubble's tail space
				panelHeight += bubble.BodyHeight -- the glass panel ends before the tail
				groupWidth = math.max(groupWidth, bubble.Width)
				if bubbleIndex < #group.Bubbles then
					local gap = Appearance.ConnectedStackGap or 0
					groupHeight += gap
					panelHeight += gap
				end
			end

			group.Frame.Size = UDim2.fromOffset(groupWidth, groupHeight)
			group.Panel.Size = UDim2.fromOffset(groupWidth, panelHeight)
			group.Content.Size = UDim2.fromOffset(groupWidth, groupHeight)
			totalHeight += groupHeight
			if groupIndex < #state.Groups then
				totalHeight += (Appearance.StackGap or 8)
			end
		end

		state.Billboard.Size = UDim2.fromOffset(
			Appearance.CanvasWidth,
			totalHeight
		)
	end

	local function updateGroupVisuals(group)
		if not group or not group.Frame.Parent then
			return
		end

		local count = #group.Bubbles
		local isConnected = count > 1

		-- When two or more messages belong together, the group frame becomes
		-- their single shared glass surface and colored outer rim.
		group.Panel.BackgroundTransparency = if isConnected then 0.055 else 1
		group.PanelStroke.Enabled = isConnected
		group.PanelGlow.Enabled = isConnected
		group.PanelStroke.Color = getAccentColor(group.Player)
		group.PanelGlow.Color = getAccentColor(group.Player)

		-- Every time a new row joins, sweep one highlight around the shared rim.
		if count < group.LastSweepCount then
			group.LastSweepCount = count
		elseif isConnected and count > group.LastSweepCount then
			group.LastSweepCount = count
			if group.PanelSweepTween then
				group.PanelSweepTween:Cancel()
			end
			group.PanelSweep.Enabled = true
			group.PanelSweepGradient.Rotation = 0
			group.PanelSweepTween = TweenService:Create(
				group.PanelSweepGradient,
				TweenInfo.new(Animation.RimSweepDuration, Enum.EasingStyle.Linear),
				{ Rotation = 360 }
			)
			local sweepTween = group.PanelSweepTween
			sweepTween.Completed:Connect(function(playbackState)
				if playbackState == Enum.PlaybackState.Completed
					and group.PanelSweep
					and group.PanelSweep.Parent then
					group.PanelSweep.Enabled = false
				end
			end)
			group.PanelSweepTween:Play()
		end

		local latestIndex = count
		for index, bubble in ipairs(group.Bubbles) do
			local isOlder = index < latestIndex
			bubble.IsOlderInGroup = isOlder

			-- Only the newest message keeps the speech nub. Older rows reclaim
			-- the tail's reserved height so the cards physically touch.
			if bubble.TailClip then
				bubble.TailClip.Visible = not isOlder
			end
			if bubble.Tail then
				bubble.Tail.Visible = not isOlder
			end

			bubble.Height = if isOlder
				then bubble.BodyHeight
				else bubble.AssemblyHeight

			if bubble.Slot and bubble.Slot.Parent then
				bubble.Slot.Size = UDim2.fromOffset(bubble.Width, bubble.Height)
			end
			if bubble.Shell and bubble.Shell.Parent then
				bubble.Shell.Size = UDim2.fromOffset(bubble.Width - 8, bubble.Height)
			end

			if bubble.Separator then
				bubble.Separator.Visible = isConnected and index > 1
			end

			local textColor = if isOlder
				then Appearance.ConnectedOlderTextColor
				else Appearance.TextColor

			for _, label in ipairs(bubble.Labels) do
				label.TextColor3 = textColor
			end

			if isConnected then
				-- The shared panel owns the group outline. Individual message cards
				-- become transparent rows inside it instead of separate capsules.
				if bubble.Card and bubble.Card.Parent then
					bubble.Card.BackgroundTransparency = 1
				end
				if bubble.Rim and bubble.Rim.Parent then
					bubble.Rim.Transparency = 1
				end
				if bubble.Glow and bubble.Glow.Parent then
					bubble.Glow.Transparency = 1
				end
				if bubble.Shadow and bubble.Shadow.Parent then
					bubble.Shadow.BackgroundTransparency = 1
				end
				if bubble.RimRunner and bubble.RimRunner.Parent then
					bubble.RimRunner.Enabled = false
				end
			else
				if bubble.Card and bubble.Card.Parent then
					bubble.Card.BackgroundTransparency = 0.04
				end
				if bubble.Rim and bubble.Rim.Parent then
					bubble.Rim.Transparency = Appearance.RimTransparency
				end
				if bubble.Glow and bubble.Glow.Parent then
					bubble.Glow.Transparency = Appearance.GlowTransparency
				end
				if bubble.Shadow and bubble.Shadow.Parent then
					bubble.Shadow.BackgroundTransparency = Appearance.ShadowTransparency
				end
				if bubble.RimRunner and bubble.RimRunner.Parent then
					bubble.RimRunner.Enabled = true
				end
			end
		end
	end

	local function createMessageGroup(state)
		-- Frame is the invisible layout wrapper. It reserves the full height,
		-- including the speech tail, so later groups never overlap it.
		local frame = Instance.new("Frame")
		frame.Name = "ConnectedMessageGroup"
		frame.BackgroundTransparency = 1
		frame.BorderSizePixel = 0
		frame.Size = UDim2.fromOffset(0, 0)
		frame.ClipsDescendants = false
		frame.Parent = state.Stack

		-- The visible glass panel ends at the bottom of the message body.
		-- The speech tail is rendered outside this panel, not trapped inside a box.
		local panel = Instance.new("Frame")
		panel.Name = "ConnectedGlassPanel"
		panel.BackgroundColor3 = Appearance.BackgroundBottom
		panel.BackgroundTransparency = 1
		panel.BorderSizePixel = 0
		panel.Position = UDim2.fromOffset(0, 0)
		panel.Size = UDim2.fromOffset(0, 0)
		panel.ClipsDescendants = false
		panel.ZIndex = 1
		panel.Parent = frame

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, Appearance.CornerRadius)
		corner.Parent = panel

		local panelGradient = Instance.new("UIGradient")
		panelGradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Appearance.BackgroundTop),
			ColorSequenceKeypoint.new(1, Appearance.BackgroundBottom),
		})
		panelGradient.Rotation = 90
		panelGradient.Parent = panel

		-- Content is a separate layer so the tail can extend beyond the panel.
		local content = Instance.new("Frame")
		content.Name = "MessageContent"
		content.BackgroundTransparency = 1
		content.BorderSizePixel = 0
		content.Size = UDim2.fromOffset(0, 0)
		content.ClipsDescendants = false
		content.ZIndex = 2
		content.Parent = frame

		local accent = getAccentColor(state.Player)

		local panelGlow = Instance.new("UIStroke")
		panelGlow.Name = "ConnectedGroupGlow"
		panelGlow.Color = accent
		panelGlow.Thickness = Appearance.GlowThickness
		panelGlow.Transparency = Appearance.GlowTransparency
		panelGlow.Enabled = false
		panelGlow.Parent = panel

		local panelStroke = Instance.new("UIStroke")
		panelStroke.Name = "ConnectedGroupRim"
		panelStroke.Color = accent
		panelStroke.Thickness = Appearance.RimThickness
		panelStroke.Transparency = Appearance.RimTransparency
		panelStroke.Enabled = false
		panelStroke.Parent = panel

		local panelSweep = Instance.new("UIStroke")
		panelSweep.Name = "ConnectedGroupRimSweep"
		panelSweep.Color = accent
		panelSweep.Thickness = Appearance.RimThickness + 1.15
		panelSweep.Transparency = 0
		panelSweep.Enabled = false
		panelSweep.Parent = panel

		local panelSweepGradient = Instance.new("UIGradient")
		panelSweepGradient.Name = "ConnectedGroupSweepGradient"
		panelSweepGradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, accent),
			ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(1, accent),
		})
		panelSweepGradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.43, 1),
			NumberSequenceKeypoint.new(0.5, 0.02),
			NumberSequenceKeypoint.new(0.57, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		panelSweepGradient.Rotation = 0
		panelSweepGradient.Parent = panelSweep

		local layout = Instance.new("UIListLayout")
		layout.FillDirection = Enum.FillDirection.Vertical
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		layout.VerticalAlignment = Enum.VerticalAlignment.Top
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Padding = UDim.new(0, Appearance.ConnectedStackGap or 0)
		layout.Parent = content

		local group = {
			Player = state.Player,
			Frame = frame,
			Panel = panel,
			Content = content,
			Layout = layout,
			PanelGlow = panelGlow,
			PanelStroke = panelStroke,
			PanelSweep = panelSweep,
			PanelSweepGradient = panelSweepGradient,
			PanelSweepTween = nil,
			LastSweepCount = 1,
			Bubbles = {},
			LastMessageAt = os.clock(),
			ExpiryToken = 0,
		}

		table.insert(state.Groups, group)
		return group
	end

	local function removeBubbleRecord(state, bubble)
		for index = #state.Bubbles, 1, -1 do
			if state.Bubbles[index] == bubble then
				table.remove(state.Bubbles, index)
				break
			end
		end

		local group = bubble.Group
		if group then
			for index = #group.Bubbles, 1, -1 do
				if group.Bubbles[index] == bubble then
					table.remove(group.Bubbles, index)
					break
				end
			end

			if #group.Bubbles == 0 then
				if group.PanelSweepTween then
					group.PanelSweepTween:Cancel()
				end
				if group.Frame then
					group.Frame:Destroy()
				end
				for index = #state.Groups, 1, -1 do
					if state.Groups[index] == group then
						table.remove(state.Groups, index)
						break
					end
				end
			else
				updateGroupVisuals(group)
			end
		end
	end

	--// IDENTITY PLATE + TYPING PRESENCE

	local function mapPreferredInput(): string
		local preferred = UserInputService.PreferredInput
		if preferred == Enum.PreferredInput.Touch then
			return "Mobile"
		elseif preferred == Enum.PreferredInput.Gamepad or preferred == Enum.PreferredInput.MicroGamepad then
			return "Controller"
		end
		return "Desktop"
	end

	local function updateIdentityPlate(state)
		if not state or not state.Alive then
			return
		end
		local player = state.Player
		local accent = getAccentColor(player)
		state.Rim.Color = accent
		state.Glow.Color = accent
		state.TypingStroke.Color = accent
		for _, dot in ipairs(state.Dots) do
			dot.TextColor3 = accent
		end
		for _, zzzLabel in ipairs(state.ZzzLabels or {}) do
			zzzLabel.TextColor3 = accent:Lerp(Color3.new(1, 1, 1), 0.20)
		end
		state.NameLabel.Text = player.DisplayName
		state.NameLabel.TextColor3 = IdentityConfig.PlateTextColor

		local showTeam = IdentityConfig.ShowTeamBadge and player.Team ~= nil
		state.TeamBadge.Visible = showTeam
		if showTeam then
			state.TeamBadge.Text = player.Team.Name
			state.TeamBadge.BackgroundColor3 = player.Team.TeamColor.Color:Lerp(Color3.fromRGB(17, 18, 24), 0.72)
			state.TeamBadge.TextColor3 = player.Team.TeamColor.Color
			state.NameLabel.Size = UDim2.new(1, if state.SleepyActive then -128 else -92, 0, 23)
			if state.SleepyFX then
				state.SleepyFX.Position = UDim2.new(1, -110, 0, 2)
			end
		else
			state.NameLabel.Size = UDim2.new(1, if state.SleepyActive then -58 else -22, 0, 23)
			if state.SleepyFX then
				state.SleepyFX.Position = UDim2.new(1, -40, 0, 2)
			end
		end

		state.UsernameLabel.Visible = IdentityConfig.ShowUsername
		state.UsernameLabel.Text = "@" .. player.Name
		state.DeviceLabel.Visible = IdentityConfig.Device.Enabled
		local device = player:GetAttribute(Config.Server.DeviceAttribute)
		local deviceText = ""
		if device == "Desktop" then
			deviceText = "DESKTOP"
		elseif device == "Mobile" then
			deviceText = "MOBILE"
		elseif device == "Controller" then
			deviceText = "GAMEPAD"
		end
		state.DeviceLabel.Text = deviceText

		local showRegion = IdentityConfig.Region.Enabled
			and player:GetAttribute(Config.Server.ShowRegionAttribute) == true
		local regionCode = player:GetAttribute(Config.Server.RegionAttribute)
		state.RegionLabel.Visible = showRegion and typeof(regionCode) == "string" and #regionCode == 2
		state.RegionLabel.Text = if state.RegionLabel.Visible then string.upper(regionCode) else ""
		state.RegionLabel.TextColor3 = accent
		state.MetadataRow.Visible = IdentityConfig.Device.Enabled or state.RegionLabel.Visible
	end

	local function stopTypingDotTweens(state)
		for _, tween in ipairs(state.DotTweens) do
			tween:Cancel()
		end
		table.clear(state.DotTweens)
	end

	local function setIdentityTyping(state, isTyping: boolean)
		if not state or not state.Alive or state.TypingActive == isTyping then
			return
		end
		state.TypingActive = isTyping
		stopTypingDotTweens(state)
		state.Typing.Visible = isTyping
		state.Typing.Size = if isTyping
			then UDim2.fromOffset(IdentityConfig.TypingWidth, IdentityConfig.TypingHeight)
			else UDim2.fromOffset(IdentityConfig.TypingWidth, 0)
		if isTyping then
			for index, dot in ipairs(state.Dots) do
				dot.TextTransparency = 0.58
				local tween = TweenService:Create(
					dot,
					TweenInfo.new(
						IdentityConfig.TypingDotDuration,
						Enum.EasingStyle.Sine,
						Enum.EasingDirection.InOut,
						-1,
						true,
						(index - 1) * 0.15
					),
					{ TextTransparency = 0.04 }
				)
				table.insert(state.DotTweens, tween)
				tween:Play()
			end
		end
	end

	local function stopSleepyZzz(state)
		state.ZzzToken = (state.ZzzToken or 0) + 1
		for _, tween in ipairs(state.ZzzTweens or {}) do
			tween:Cancel()
		end
		table.clear(state.ZzzTweens or {})
		if state.SleepyFX then
			state.SleepyFX.Visible = false
		end
		for _, label in ipairs(state.ZzzLabels or {}) do
			label.TextTransparency = 1
		end
	end

	local function startSleepyZzz(state)
		state.ZzzToken = (state.ZzzToken or 0) + 1
		local token = state.ZzzToken
		state.SleepyFX.Visible = true
		local accent = getAccentColor(state.Player)

		for index, label in ipairs(state.ZzzLabels) do
			label.TextColor3 = accent:Lerp(Color3.new(1, 1, 1), 0.20)
			label.TextTransparency = 0.12
			label.Position = UDim2.fromOffset(0, 9)
			task.delay((index - 1) * PresenceConfig.Zzz.Stagger, function()
				if not state.Alive or not state.SleepyActive or state.ZzzToken ~= token then
					return
				end
				local tween = TweenService:Create(
					label,
					TweenInfo.new(
						PresenceConfig.Zzz.CycleDuration,
						Enum.EasingStyle.Sine,
						Enum.EasingDirection.Out,
						-1,
						false
					),
					{
						Position = UDim2.fromOffset(2, 9 - PresenceConfig.Zzz.FloatPixels),
						TextTransparency = 1,
					}
				)
				table.insert(state.ZzzTweens, tween)
				tween:Play()
			end)
		end
	end

	local function setIdentitySleepy(state, isSleepy: boolean)
		if not state or not state.Alive or state.SleepyActive == isSleepy then
			return
		end
		state.SleepyActive = isSleepy
		updateIdentityPlate(state)
		if isSleepy then
			startSleepyZzz(state)
		else
			stopSleepyZzz(state)
		end
	end

	local function destroyIdentityLayer(state)
		if not state or not state.Alive then
			return
		end
		stopSleepyZzz(state)
		state.Alive = false
		stopTypingDotTweens(state)
		for _, connection in ipairs(state.Connections) do
			connection:Disconnect()
		end
		if identityLayers[state.Player] == state then
			identityLayers[state.Player] = nil
		end
		if state.Billboard then
			state.Billboard:Destroy()
		end
	end

	local function createIdentityLayer(player: Player, character: Model, anchor: BasePart)
		local billboard = Instance.new("BillboardGui")
		billboard.Name = "ModernIdentityPlate"
		billboard.Adornee = anchor
		billboard.Size = UDim2.fromOffset(IdentityConfig.PlateWidth, IdentityConfig.PlateCanvasHeight)
		billboard.SizeOffset = Vector2.new(0, 0.5)
		billboard.StudsOffset = Vector3.new(0, IdentityConfig.PlateHeightAboveHead, 0)
		billboard.AlwaysOnTop = true
		billboard.LightInfluence = 0
		billboard.MaxDistance = IdentityConfig.DistanceFadeEnd + 5
		billboard.ClipsDescendants = false
		billboard.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		billboard.Parent = PlayerGui

		local canvas = Instance.new("CanvasGroup")
		canvas.Name = "IdentityCanvas"
		canvas.BackgroundTransparency = 1
		canvas.BorderSizePixel = 0
		canvas.Size = UDim2.fromScale(1, 1)
		canvas.GroupTransparency = 0
		canvas.Parent = billboard

		local list = Instance.new("UIListLayout")
		list.FillDirection = Enum.FillDirection.Vertical
		list.HorizontalAlignment = Enum.HorizontalAlignment.Center
		list.VerticalAlignment = Enum.VerticalAlignment.Bottom
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Padding = UDim.new(0, 4)
		list.Parent = canvas

		local typing = Instance.new("Frame")
		typing.Name = "TypingCapsule"
		typing.BackgroundColor3 = IdentityConfig.PlateBackgroundBottom
		typing.BackgroundTransparency = 0.08
		typing.BorderSizePixel = 0
		typing.Size = UDim2.fromOffset(IdentityConfig.TypingWidth, 0)
		typing.Visible = false
		typing.LayoutOrder = 1
		typing.Parent = canvas
		local typingCorner = Instance.new("UICorner")
		typingCorner.CornerRadius = UDim.new(1, 0)
		typingCorner.Parent = typing
		local typingStroke = Instance.new("UIStroke")
		typingStroke.Thickness = 1
		typingStroke.Transparency = 0.16
		typingStroke.Parent = typing
		local dotLayout = Instance.new("UIListLayout")
		dotLayout.FillDirection = Enum.FillDirection.Horizontal
		dotLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		dotLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		dotLayout.Padding = UDim.new(0, 3)
		dotLayout.Parent = typing

		local dots = {}
		for index = 1, 3 do
			local dot = Instance.new("TextLabel")
			dot.Name = "TypingDot" .. index
			dot.BackgroundTransparency = 1
			dot.Size = UDim2.fromOffset(IdentityConfig.TypingDotSize, IdentityConfig.TypingDotSize)
			dot.Font = Enum.Font.GothamBold
			dot.Text = "•"
			dot.TextSize = 17
			dot.TextColor3 = Color3.new(1, 1, 1)
			dot.TextTransparency = 0.55
			dot.Parent = typing
			table.insert(dots, dot)
		end

		local plate = Instance.new("Frame")
		plate.Name = "IdentityPlate"
		plate.BackgroundColor3 = IdentityConfig.PlateBackgroundBottom
		plate.BackgroundTransparency = 0.10
		plate.BorderSizePixel = 0
		plate.Size = UDim2.fromOffset(IdentityConfig.PlateWidth - 8, IdentityConfig.PlateHeight)
		plate.LayoutOrder = 2
		plate.ClipsDescendants = true
		plate.Parent = canvas
		local plateCorner = Instance.new("UICorner")
		plateCorner.CornerRadius = UDim.new(0, IdentityConfig.PlateCornerRadius)
		plateCorner.Parent = plate
		local plateGradient = Instance.new("UIGradient")
		plateGradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, IdentityConfig.PlateBackgroundTop),
			ColorSequenceKeypoint.new(1, IdentityConfig.PlateBackgroundBottom),
		})
		plateGradient.Rotation = 90
		plateGradient.Parent = plate

		local glow = Instance.new("UIStroke")
		glow.Name = "IdentityGlow"
		glow.Thickness = IdentityConfig.PlateGlowThickness
		glow.Transparency = 0.90
		glow.Parent = plate
		local rim = Instance.new("UIStroke")
		rim.Name = "IdentityRim"
		rim.Thickness = IdentityConfig.PlateRimThickness
		rim.Transparency = 0.10
		rim.Parent = plate

		local nameLabel = Instance.new("TextLabel")
		nameLabel.Name = "DisplayName"
		nameLabel.BackgroundTransparency = 1
		nameLabel.Position = UDim2.fromOffset(11, 3)
		nameLabel.Size = UDim2.new(1, -22, 0, 23)
		nameLabel.FontFace = FONT_FACE
		nameLabel.TextSize = IdentityConfig.PlateNameSize
		nameLabel.TextXAlignment = Enum.TextXAlignment.Left
		nameLabel.TextYAlignment = Enum.TextYAlignment.Center
		nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
		nameLabel.Text = player.DisplayName
		nameLabel.Parent = plate

		local sleepyFX = Instance.new("Frame")
		sleepyFX.Name = "SleepyZzz"
		sleepyFX.BackgroundTransparency = 1
		sleepyFX.BorderSizePixel = 0
		sleepyFX.Position = UDim2.new(1, -40, 0, 2)
		sleepyFX.Size = UDim2.fromOffset(PresenceConfig.Zzz.Width, PresenceConfig.Zzz.Height)
		sleepyFX.ClipsDescendants = true
		sleepyFX.Visible = false
		sleepyFX.ZIndex = 5
		sleepyFX.Parent = plate

		local zzzLabels = {}
		for index = 1, 2 do
			local zzz = Instance.new("TextLabel")
			zzz.Name = "ZzzStream" .. index
			zzz.BackgroundTransparency = 1
			zzz.BorderSizePixel = 0
			zzz.Position = UDim2.fromOffset(0, 9)
			zzz.Size = UDim2.fromOffset(PresenceConfig.Zzz.Width, PresenceConfig.Zzz.Height)
			zzz.FontFace = FONT_FACE
			zzz.Text = "Zzz"
			zzz.TextSize = PresenceConfig.Zzz.TextSize
			zzz.TextColor3 = getAccentColor(player)
			zzz.TextTransparency = 1
			zzz.TextXAlignment = Enum.TextXAlignment.Center
			zzz.TextYAlignment = Enum.TextYAlignment.Center
			zzz.ZIndex = 6
			zzz.Parent = sleepyFX
			table.insert(zzzLabels, zzz)
		end

		local teamBadge = Instance.new("TextLabel")
		teamBadge.Name = "TeamBadge"
		teamBadge.AnchorPoint = Vector2.new(1, 0)
		teamBadge.Position = UDim2.new(1, -8, 0, 6)
		teamBadge.Size = UDim2.fromOffset(66, 15)
		teamBadge.BackgroundColor3 = Color3.fromRGB(35, 36, 45)
		teamBadge.BackgroundTransparency = 0.12
		teamBadge.BorderSizePixel = 0
		teamBadge.Font = Enum.Font.GothamSemibold
		teamBadge.TextSize = 9
		teamBadge.TextTruncate = Enum.TextTruncate.AtEnd
		teamBadge.TextXAlignment = Enum.TextXAlignment.Center
		teamBadge.Parent = plate
		local teamCorner = Instance.new("UICorner")
		teamCorner.CornerRadius = UDim.new(1, 0)
		teamCorner.Parent = teamBadge

		local usernameLabel = Instance.new("TextLabel")
		usernameLabel.Name = "Username"
		usernameLabel.BackgroundTransparency = 1
		usernameLabel.Position = UDim2.fromOffset(11, 25)
		usernameLabel.Size = UDim2.new(1, -128, 0, 12)
		usernameLabel.Font = Enum.Font.Gotham
		usernameLabel.TextSize = IdentityConfig.PlateMetaSize
		usernameLabel.TextColor3 = IdentityConfig.SecondaryTextColor
		usernameLabel.TextXAlignment = Enum.TextXAlignment.Left
		usernameLabel.TextTruncate = Enum.TextTruncate.AtEnd
		usernameLabel.Visible = IdentityConfig.ShowUsername
		usernameLabel.Parent = plate

		local metadataRow = Instance.new("Frame")
		metadataRow.Name = "MetadataRow"
		metadataRow.AnchorPoint = Vector2.new(1, 0)
		metadataRow.Position = UDim2.new(1, -10, 0, 25)
		metadataRow.Size = UDim2.fromOffset(104, 12)
		metadataRow.BackgroundTransparency = 1
		metadataRow.Parent = plate
		local metadataLayout = Instance.new("UIListLayout")
		metadataLayout.FillDirection = Enum.FillDirection.Horizontal
		metadataLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
		metadataLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		metadataLayout.Padding = UDim.new(0, 7)
		metadataLayout.SortOrder = Enum.SortOrder.LayoutOrder
		metadataLayout.Parent = metadataRow

		local deviceLabel = Instance.new("TextLabel")
		deviceLabel.Name = "DeviceBadge"
		deviceLabel.BackgroundTransparency = 1
		deviceLabel.AutomaticSize = Enum.AutomaticSize.X
		deviceLabel.Size = UDim2.fromOffset(0, 12)
		deviceLabel.Font = Enum.Font.GothamSemibold
		deviceLabel.TextSize = IdentityConfig.PlateMetaSize
		deviceLabel.TextColor3 = IdentityConfig.SecondaryTextColor
		deviceLabel.TextXAlignment = Enum.TextXAlignment.Right
		deviceLabel.LayoutOrder = 1
		deviceLabel.Parent = metadataRow

		local regionLabel = Instance.new("TextLabel")
		regionLabel.Name = "RegionBadge"
		regionLabel.BackgroundTransparency = 1
		regionLabel.AutomaticSize = Enum.AutomaticSize.X
		regionLabel.Size = UDim2.fromOffset(0, 12)
		regionLabel.Font = Enum.Font.GothamBold
		regionLabel.TextSize = IdentityConfig.PlateMetaSize
		regionLabel.TextXAlignment = Enum.TextXAlignment.Right
		regionLabel.LayoutOrder = 2
		regionLabel.Visible = false
		regionLabel.Parent = metadataRow

		local state = {
			Player = player,
			Character = character,
			Anchor = anchor,
			Billboard = billboard,
			Canvas = canvas,
			Plate = plate,
			Rim = rim,
			Glow = glow,
			NameLabel = nameLabel,
			SleepyFX = sleepyFX,
			ZzzLabels = zzzLabels,
			ZzzTweens = {},
			ZzzToken = 0,
			SleepyActive = false,
			TeamBadge = teamBadge,
			UsernameLabel = usernameLabel,
			MetadataRow = metadataRow,
			DeviceLabel = deviceLabel,
			RegionLabel = regionLabel,
			Typing = typing,
			TypingStroke = typingStroke,
			Dots = dots,
			DotTweens = {},
			TypingActive = false,
			Connections = {},
			Alive = true,
			LastDistanceTransparency = -1,
		}

		typingStroke.Color = getAccentColor(player)
		state.Connections = {
			player:GetPropertyChangedSignal("Team"):Connect(function()
				updateIdentityPlate(state)
			end),
			player:GetPropertyChangedSignal("TeamColor"):Connect(function()
				updateIdentityPlate(state)
			end),
			player:GetPropertyChangedSignal("DisplayName"):Connect(function()
				updateIdentityPlate(state)
			end),
			player:GetAttributeChangedSignal(Config.Server.AccentAttribute):Connect(function()
				updateIdentityPlate(state)
			end),
			player:GetAttributeChangedSignal(Config.Server.DeviceAttribute):Connect(function()
				updateIdentityPlate(state)
			end),
			player:GetAttributeChangedSignal(Config.Server.RegionAttribute):Connect(function()
				updateIdentityPlate(state)
			end),
			player:GetAttributeChangedSignal(Config.Server.ShowRegionAttribute):Connect(function()
				updateIdentityPlate(state)
			end),
			player:GetAttributeChangedSignal(Config.Server.TypingAttribute):Connect(function()
				setIdentityTyping(state, player:GetAttribute(Config.Server.TypingAttribute) == true)
			end),
			player:GetAttributeChangedSignal(PresenceConfig.SleepyAttribute):Connect(function()
				setIdentitySleepy(state, player:GetAttribute(PresenceConfig.SleepyAttribute) == true)
			end),
		}
		identityLayers[player] = state
		updateIdentityPlate(state)
		setIdentityTyping(state, player:GetAttribute(Config.Server.TypingAttribute) == true)
		setIdentitySleepy(state, player:GetAttribute(PresenceConfig.SleepyAttribute) == true)
		return state
	end

	local function attachIdentityForCharacter(player: Player, character: Model)
		task.spawn(function()
			-- Resolve the anchor locally here so this function does not depend on
			-- declaration order elsewhere in the renderer.
			local anchor = character:FindFirstChild("Head")
			if not (anchor and anchor:IsA("BasePart")) then
				anchor = character:FindFirstChild("HumanoidRootPart")
			end
			if not (anchor and anchor:IsA("BasePart")) then
				anchor = character:WaitForChild("Head", Limits.HeadWaitSeconds + 2)
			end
			if not (anchor and anchor:IsA("BasePart")) then
				anchor = nil
			end
			if not anchor or player.Character ~= character then
				return
			end
			local existing = identityLayers[player]
			if existing then
				destroyIdentityLayer(existing)
			end
			createIdentityLayer(player, character, anchor)
		end)
	end

	-- One small privacy panel lets each player opt into sharing country-only metadata.
	local function createIdentitySettings()
		if not IdentityConfig.SettingsButtonEnabled or not IdentityConfig.Region.Enabled then
			return
		end
		local gui = Instance.new("ScreenGui")
		gui.Name = "ModernIdentitySettings"
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.DisplayOrder = 30
		gui.Parent = PlayerGui

		local button = Instance.new("TextButton")
		button.Name = "IdentitySettingsButton"
		button.AnchorPoint = Vector2.new(1, 1)
		button.Position = UDim2.new(1, -18, 1, -92)
		button.Size = UDim2.fromOffset(42, 30)
		button.BackgroundColor3 = IdentityConfig.PlateBackgroundBottom
		button.BackgroundTransparency = 0.08
		button.BorderSizePixel = 0
		button.Text = "ID"
		button.TextColor3 = IdentityConfig.PlateTextColor
		button.TextSize = 12
		button.Font = Enum.Font.GothamBold
		button.Parent = gui
		local buttonCorner = Instance.new("UICorner")
		buttonCorner.CornerRadius = UDim.new(0, 9)
		buttonCorner.Parent = button
		local buttonStroke = Instance.new("UIStroke")
		buttonStroke.Color = getAccentColor(LocalPlayer)
		buttonStroke.Transparency = 0.18
		buttonStroke.Thickness = 1
		buttonStroke.Parent = button

		local panel = Instance.new("Frame")
		panel.Name = "PrivacyPanel"
		panel.AnchorPoint = Vector2.new(1, 1)
		panel.Position = UDim2.new(1, -18, 1, -130)
		panel.Size = UDim2.fromOffset(236, 112)
		panel.BackgroundColor3 = IdentityConfig.PlateBackgroundBottom
		panel.BackgroundTransparency = 0.04
		panel.BorderSizePixel = 0
		panel.Visible = false
		panel.Parent = gui
		local panelCorner = Instance.new("UICorner")
		panelCorner.CornerRadius = UDim.new(0, 12)
		panelCorner.Parent = panel
		local panelStroke = Instance.new("UIStroke")
		panelStroke.Color = getAccentColor(LocalPlayer)
		panelStroke.Transparency = 0.24
		panelStroke.Thickness = 1
		panelStroke.Parent = panel

		local title = Instance.new("TextLabel")
		title.BackgroundTransparency = 1
		title.Position = UDim2.fromOffset(12, 8)
		title.Size = UDim2.new(1, -24, 0, 18)
		title.Font = Enum.Font.GothamBold
		title.Text = "IDENTITY PRIVACY"
		title.TextSize = 11
		title.TextColor3 = IdentityConfig.PlateTextColor
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.Parent = panel

		local note = Instance.new("TextLabel")
		note.BackgroundTransparency = 1
		note.Position = UDim2.fromOffset(12, 28)
		note.Size = UDim2.new(1, -24, 0, 27)
		note.Font = Enum.Font.Gotham
		note.Text = "Optional country badge. Country only; no city or precise location."
		note.TextSize = 10
		note.TextColor3 = IdentityConfig.SecondaryTextColor
		note.TextWrapped = true
		note.TextXAlignment = Enum.TextXAlignment.Left
		note.TextYAlignment = Enum.TextYAlignment.Top
		note.Parent = panel

		local toggle = Instance.new("TextButton")
		toggle.Name = "CountryBadgeToggle"
		toggle.Position = UDim2.fromOffset(12, 65)
		toggle.Size = UDim2.new(1, -24, 0, 34)
		toggle.BackgroundColor3 = Color3.fromRGB(39, 40, 50)
		toggle.BorderSizePixel = 0
		toggle.Font = Enum.Font.GothamSemibold
		toggle.TextSize = 11
		toggle.TextColor3 = IdentityConfig.PlateTextColor
		toggle.Parent = panel
		local toggleCorner = Instance.new("UICorner")
		toggleCorner.CornerRadius = UDim.new(0, 8)
		toggleCorner.Parent = toggle

		local function refreshToggle()
			local enabled = LocalPlayer:GetAttribute(Config.Server.ShowRegionAttribute) == true
			toggle.Text = if enabled then "COUNTRY BADGE  •  ON" else "COUNTRY BADGE  •  OFF"
		end
		refreshToggle()
		LocalPlayer:GetAttributeChangedSignal(Config.Server.ShowRegionAttribute):Connect(refreshToggle)
		toggle.Activated:Connect(function()
			local enabled = LocalPlayer:GetAttribute(Config.Server.ShowRegionAttribute) == true
			Remote:FireServer("Region", not enabled)
		end)
		button.Activated:Connect(function()
			panel.Visible = not panel.Visible
		end)
		LocalPlayer:GetAttributeChangedSignal(Config.Server.AccentAttribute):Connect(function()
			local accent = getAccentColor(LocalPlayer)
			buttonStroke.Color = accent
			panelStroke.Color = accent
		end)
	end

	local function startDeviceDetection()
		local function sendDevice()
			Remote:FireServer("Device", mapPreferredInput())
		end
		sendDevice()
		UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(sendDevice)
	end

	local function startTypingDetection()
		local inputBar = TextChatService:FindFirstChildOfClass("ChatInputBarConfiguration")
		if not inputBar then
			inputBar = TextChatService:WaitForChild("ChatInputBarConfiguration", 8)
		end
		if not inputBar or not inputBar:IsA("ChatInputBarConfiguration") then
			context:Warn("Default chat input configuration not found; typing presence is unavailable.")
			return
		end

		local localTyping = false
		local debounceToken = 0
		local inputBox = inputBar.TextBox
		local hasInputBox = inputBox ~= nil and inputBox:IsA("TextBox")
		local function setLocalTyping(value: boolean)
			if localTyping == value then
				return
			end
			localTyping = value
			Remote:FireServer("Typing", value)
		end

		local function scheduleTypingStart()
			debounceToken += 1
			local token = debounceToken
			task.delay(IdentityConfig.TypingDebounce, function()
				local hasDraft = not hasInputBox or (inputBox :: TextBox).Text ~= ""
				if token == debounceToken and inputBar.IsFocused and hasDraft then
					setLocalTyping(true)
				end
			end)
		end

		local function onFocusChanged()
			debounceToken += 1
			if inputBar.IsFocused then
				if not hasInputBox or (inputBox :: TextBox).Text ~= "" then
					scheduleTypingStart()
				end
			else
				setLocalTyping(false)
			end
		end

		inputBar:GetPropertyChangedSignal("IsFocused"):Connect(onFocusChanged)
		if hasInputBox then
			(inputBox :: TextBox):GetPropertyChangedSignal("Text"):Connect(function()
				if inputBar.IsFocused and (inputBox :: TextBox).Text ~= "" then
					scheduleTypingStart()
				else
					debounceToken += 1
					setLocalTyping(false)
				end
			end)
		end
		if inputBar.IsFocused then
			onFocusChanged()
		end
		-- Keep the server-side typing timeout alive while the default input stays focused.
		task.spawn(function()
			while inputBar.Parent do
				task.wait(IdentityConfig.TypingHeartbeat)
				if localTyping and inputBar.IsFocused then
					Remote:FireServer("Typing", true)
				elseif localTyping and not inputBar.IsFocused then
					setLocalTyping(false)
				end
			end
		end)
		-- If a message is sent while the input retains focus, briefly clear presence.
		TextChatService.MessageReceived:Connect(function(message)
			if message.TextSource and message.TextSource.UserId == LocalPlayer.UserId then
				setLocalTyping(false)
			end
		end)
	end

	local function startPresenceDetection()
		if not PresenceConfig.Enabled then
			return
		end

		local afkTimeout = PresenceConfig.AFKTimeout
		if RunService:IsStudio() and PresenceConfig.StudioTestMode then
			afkTimeout = PresenceConfig.StudioTestTimeout
			context:Log(("Studio AFK test mode: Sleepy after %d seconds."):format(afkTimeout))
		end

		local lastActivityAt = os.clock()
		local isSleepy = false
		local isSpectral = false
		local windowFocused = true

		local function setSleepy(value: boolean)
			if isSleepy == value then
				return
			end
			isSleepy = value
			Remote:FireServer("Sleepy", value)
		end

		local function setSpectral(value: boolean)
			if isSpectral == value then
				return
			end
			isSpectral = value
			Remote:FireServer("Spectral", value)
		end

		local function registerActivity()
			if not windowFocused then
				return
			end
			lastActivityAt = os.clock()
			if isSleepy then
				setSleepy(false)
			end
		end

		-- Any meaningful input wakes the player. Mouse movement is tracked separately
		-- because Roblox reports it through InputChanged rather than InputBegan.
		UserInputService.InputBegan:Connect(function(_input, _gameProcessed)
			registerActivity()
		end)

		UserInputService.InputChanged:Connect(function(input, _gameProcessed)
			local inputType = input.UserInputType
			if inputType == Enum.UserInputType.MouseMovement
				or inputType == Enum.UserInputType.MouseWheel
				or inputType == Enum.UserInputType.Touch
				or string.match(inputType.Name, "^Gamepad") ~= nil then
				registerActivity()
			end
		end)

		if PresenceConfig.SpectralOnWindowUnfocused then
			UserInputService.WindowFocusReleased:Connect(function()
				windowFocused = false
				setSpectral(true)
			end)
			UserInputService.WindowFocused:Connect(function()
				windowFocused = true
				setSpectral(false)
				-- Regaining focus alone does not wake a player; a real input does.
			end)
		end

		-- Player.Idled is a second signal from Roblox's own idle classification.
		-- It fires only on the client and supplements the more precise local timer.
		LocalPlayer.Idled:Connect(function(idleSeconds)
			if typeof(idleSeconds) == "number" and idleSeconds >= afkTimeout then
				setSleepy(true)
			end
		end)

		Remote:FireServer("Sleepy", false)
		Remote:FireServer("Spectral", false)

		task.spawn(function()
			while LocalPlayer.Parent do
				task.wait(PresenceConfig.PollInterval)
				if not isSleepy and os.clock() - lastActivityAt >= afkTimeout then
					setSleepy(true)
				end
			end
		end)
	end

	local function createLayer(player: Player, character: Model, anchor: BasePart)
		local billboard = Instance.new("BillboardGui")
		billboard.Name = "ModernOverheadChat"
		billboard.Adornee = anchor
		billboard.Size = UDim2.fromOffset(Appearance.CanvasWidth, 80)
		billboard.SizeOffset = Vector2.new(0, 0.5)
		billboard.StudsOffset = Vector3.new(0, Appearance.HeightAboveHead, 0)
		billboard.AlwaysOnTop = true
		billboard.LightInfluence = 0
		billboard.MaxDistance = Appearance.MaxDistance
		billboard.ClipsDescendants = false
		billboard.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		billboard.Parent = PlayerGui

		local stack = Instance.new("Frame")
		stack.Name = "BubbleStack"
		stack.BackgroundTransparency = 1
		stack.BorderSizePixel = 0
		stack.Size = UDim2.fromScale(1, 1)
		stack.ClipsDescendants = false
		stack.Parent = billboard

		local listLayout = Instance.new("UIListLayout")
		listLayout.FillDirection = Enum.FillDirection.Vertical
		listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		-- Center the whole stack in its BillboardGui canvas. Bottom alignment left
		-- a lone message visibly pinned to the lower edge of the overhead area.
		listLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		listLayout.SortOrder = Enum.SortOrder.LayoutOrder
		listLayout.Padding = UDim.new(0, Appearance.StackGap or 8)
		listLayout.Parent = stack

		local state = {
			Player = player,
			Character = character,
			Anchor = anchor,
			Billboard = billboard,
			Stack = stack,
			Bubbles = {},
			Groups = {},
			Connections = {},
			Alive = true,
		}

		state.Connections = {
			player:GetPropertyChangedSignal("Team"):Connect(function()
				updateLayerAccent(state)
			end),
			player:GetPropertyChangedSignal("TeamColor"):Connect(function()
				updateLayerAccent(state)
			end),
			player:GetAttributeChangedSignal(Config.Server.AccentAttribute):Connect(function()
				updateLayerAccent(state)
			end),
		}

		layers[player] = state
		return state
	end

	local function findCharacterAnchor(character: Model): BasePart?
		local head = character:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			return head
		end

		local root = character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			return root
		end

		if character.PrimaryPart then
			return character.PrimaryPart
		end

		for _, descendant in ipairs(character:GetDescendants()) do
			if descendant:IsA("BasePart") then
				return descendant
			end
		end

		return nil
	end

	local function getLayer(player: Player, character: Model, anchor: BasePart)
		local existing = layers[player]

		if existing
			and existing.Alive
			and existing.Character == character
			and existing.Billboard.Parent then
			if existing.Anchor ~= anchor then
				existing.Anchor = anchor
				existing.Billboard.Adornee = anchor
			end
			return existing
		end

		if existing then
			destroyLayer(existing)
		end

		return createLayer(player, character, anchor)
	end

	local function removeBubble(state, bubble, animate: boolean)
		if not state.Alive or bubble.Removing then
			return
		end

		bubble.Removing = true

		for _, tween in ipairs({
			bubble.RimSweepTween,
			bubble.GlowBreathTween,
			bubble.RimBreathTween,
		}) do
			if tween then
				tween:Cancel()
			end
		end

		if animate and bubble.Card.Parent then
			local exitInfo = TweenInfo.new(
				Animation.ExitDuration,
				Enum.EasingStyle.Quad,
				Enum.EasingDirection.In
			)

			TweenService:Create(bubble.Shell, exitInfo, {
				Rotation = Animation.ExitAngle,
				Position = UDim2.new(0.5, 0, 0, -12),
			}):Play()

			TweenService:Create(bubble.Card, exitInfo, {
				BackgroundTransparency = 1,
			}):Play()

			TweenService:Create(bubble.Tail, exitInfo, {
				BackgroundTransparency = 1,
			}):Play()

			TweenService:Create(bubble.TailRim, exitInfo, {
				Transparency = 1,
			}):Play()

			TweenService:Create(bubble.TailGlow, exitInfo, {
				Transparency = 1,
			}):Play()

			TweenService:Create(bubble.Rim, exitInfo, {
				Transparency = 1,
			}):Play()

			TweenService:Create(bubble.Glow, exitInfo, {
				Transparency = 1,
			}):Play()

			TweenService:Create(bubble.Shadow, exitInfo, {
				BackgroundTransparency = 1,
			}):Play()

			for _, label in ipairs(bubble.Labels) do
				TweenService:Create(label, exitInfo, {
					TextTransparency = 1,
				}):Play()
			end
		end

		local delaySeconds = if animate then Animation.ExitDuration else 0
		task.delay(delaySeconds, function()
			if bubble.Slot and bubble.Slot.Parent then
				bubble.Slot:Destroy()
			end

			if not state.Alive then
				return
			end

			removeBubbleRecord(state, bubble)
			refreshLayer(state)
		end)
	end


	local function scheduleGroupExpiration(state, group, holdDuration: number)
		group.ExpiryToken += 1
		local token = group.ExpiryToken

		task.delay(holdDuration, function()
			if not state.Alive or not group.Frame.Parent then
				return
			end
			if group.ExpiryToken ~= token then
				return
			end

			-- Expire the conversation burst as one unit. A later message increments
			-- the token and refreshes the whole group, so earlier rows do not vanish
			-- while the player is still building the same thought.
			local snapshot = table.clone(group.Bubbles)
			for _, bubble in ipairs(snapshot) do
				if not bubble.Removing then
					removeBubble(state, bubble, true)
				end
			end
		end)
	end

	local function createBubble(state, messageText: string)
		if not state.Alive then
			return
		end

		local displayText = limitDisplayText(messageText)
		local glyphLayout, width, height = layoutMessage(displayText)
		if #glyphLayout == 0 then
			return
		end

		-- Keep the per-player GUI count bounded. Oldest messages are removed first.
		while #state.Bubbles >= Limits.MaxBubblesPerPlayer do
			local oldest = state.Bubbles[1]
			oldest.Removing = true
			if oldest.Slot then
				oldest.Slot:Destroy()
			end
			removeBubbleRecord(state, oldest)
		end

		local now = os.clock()
		local group = state.Groups[#state.Groups]
		local connectionWindow = Animation.ConnectionWindow or 15.0
		if not group or (now - group.LastMessageAt) > connectionWindow then
			group = createMessageGroup(state)
		end
		group.LastMessageAt = now

		local slot = Instance.new("Frame")
		slot.Name = "BubbleSlot"
		slot.BackgroundTransparency = 1
		slot.BorderSizePixel = 0
		local tailSize = Appearance.TailSize or 15
		local tailDepth = Appearance.TailVisibleDepth or 11
		local assemblyHeight = height + tailDepth + 2

		slot.Size = UDim2.fromOffset(width, assemblyHeight)
		slot.ClipsDescendants = false
		slot.Parent = group.Content
		slot.LayoutOrder = #group.Bubbles + 1

		-- The assembly rotates as one piece so the tail swings with the card.
		local shell = Instance.new("Frame")
		shell.Name = "BubbleAssembly"
		shell.AnchorPoint = Vector2.new(0.5, 0)
		shell.Position = UDim2.new(0.5, 0, 0, 5)
		shell.Size = UDim2.fromOffset(width - 8, assemblyHeight)
		shell.BackgroundTransparency = 1
		shell.BorderSizePixel = 0
		shell.ClipsDescendants = false
		shell.Rotation = Animation.SwingStartAngle
		shell.ZIndex = 1
		shell.Parent = slot

		local shadow = Instance.new("Frame")
		shadow.Name = "Shadow"
		shadow.AnchorPoint = Vector2.new(0.5, 0)
		shadow.Position = UDim2.new(0.5, 0, 0, 4)
		shadow.Size = UDim2.fromOffset(width - 8, height)
		shadow.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
		shadow.BackgroundTransparency = Appearance.ShadowTransparency
		shadow.BorderSizePixel = 0
		shadow.ZIndex = 1
		shadow.Parent = shell

		local shadowCorner = Instance.new("UICorner")
		shadowCorner.CornerRadius = UDim.new(0, Appearance.CornerRadius)
		shadowCorner.Parent = shadow

		local accent = getAccentColor(state.Player)

		-- Render only the lower half of the rotated square. A clipping viewport
		-- physically removes the upper half, so the tail can never read as a diamond.
		-- The 2px overlap lets it cover the body's bottom rim and blend into the card.
		local tailOverlap = Appearance.TailClipOverlap or 2
		local tailClip = Instance.new("Frame")
		tailClip.Name = "SpeechTailClip"
		tailClip.AnchorPoint = Vector2.new(0.5, 0)
		tailClip.Position = UDim2.new(0.5, 0, 0, height - tailOverlap)
		tailClip.Size = UDim2.fromOffset(tailSize * 2, tailDepth + tailOverlap)
		tailClip.BackgroundTransparency = 1
		tailClip.BorderSizePixel = 0
		tailClip.ClipsDescendants = true
		tailClip.ZIndex = 4
		tailClip.Parent = shell

		local tail = Instance.new("Frame")
		tail.Name = "SpeechTail"
		tail.AnchorPoint = Vector2.new(0.5, 0.5)
		tail.Position = UDim2.new(0.5, 0, 0, tailOverlap)
		tail.Size = UDim2.fromOffset(tailSize, tailSize)
		tail.Rotation = 45
		tail.BackgroundColor3 = Appearance.BackgroundBottom
		tail.BackgroundTransparency = 0
		tail.BorderSizePixel = 0
		tail.ZIndex = 4
		tail.Parent = tailClip

		local tailCorner = Instance.new("UICorner")
		tailCorner.CornerRadius = UDim.new(0, 2)
		tailCorner.Parent = tail

		local tailGlow = Instance.new("UIStroke")
		tailGlow.Name = "TailGlow"
		tailGlow.Color = accent
		tailGlow.Thickness = Appearance.GlowThickness
		tailGlow.Transparency = 0.96
		tailGlow.Parent = tail

		local tailRim = Instance.new("UIStroke")
		tailRim.Name = "TailRim"
		tailRim.Color = accent
		tailRim.Thickness = Appearance.RimThickness
		tailRim.Transparency = 0.60
		tailRim.Parent = tail

		local card = Instance.new("Frame")
		card.Name = "BubbleCard"
		card.AnchorPoint = Vector2.new(0.5, 0)
		card.Position = UDim2.new(0.5, 0, 0, 0)
		card.Size = UDim2.fromOffset(width - 8, height)
		card.BackgroundColor3 = Appearance.BackgroundBottom
		card.BackgroundTransparency = 0.08
		card.BorderSizePixel = 0
		card.ClipsDescendants = true
		card.Rotation = 0
		card.ZIndex = 3
		card.Parent = shell

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, Appearance.CornerRadius)
		corner.Parent = card

		local gradient = Instance.new("UIGradient")
		gradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Appearance.BackgroundTop),
			ColorSequenceKeypoint.new(1, Appearance.BackgroundBottom),
		})
		gradient.Rotation = 90
		gradient.Parent = card

		local glow = Instance.new("UIStroke")
		glow.Name = "AccentGlow"
		glow.Color = accent
		glow.Thickness = Appearance.GlowThickness
		glow.Transparency = 0.96
		glow.Parent = card

		local rim = Instance.new("UIStroke")
		rim.Name = "AccentRim"
		rim.Color = accent
		rim.Thickness = Appearance.RimThickness
		rim.Transparency = 0.60
		rim.Parent = card

		-- A narrow luminous band travels around the rim after the swing settles.
		-- The base rim remains visible underneath it throughout the effect.
		local rimRunner = Instance.new("UIStroke")
		rimRunner.Name = "TravelingRimLight"
		rimRunner.Color = accent
		rimRunner.Thickness = Appearance.RimThickness + 1.15
		rimRunner.Transparency = 0
		rimRunner.Parent = card

		local rimRunnerGradient = Instance.new("UIGradient")
		rimRunnerGradient.Name = "TravelingLightGradient"
		rimRunnerGradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, accent),
			ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(1, accent),
		})
		rimRunnerGradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.43, 1),
			NumberSequenceKeypoint.new(0.5, 0.02),
			NumberSequenceKeypoint.new(0.57, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		rimRunnerGradient.Rotation = 0
		rimRunnerGradient.Parent = rimRunner

		local highlight = Instance.new("Frame")
		highlight.Name = "TopHighlight"
		highlight.Position = UDim2.fromOffset(15, 1)
		highlight.Size = UDim2.new(1, -30, 0, 1)
		highlight.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		highlight.BackgroundTransparency = 0.90
		highlight.BorderSizePixel = 0
		highlight.ZIndex = 3
		highlight.Parent = card

		local separator = Instance.new("Frame")
		separator.Name = "ConnectedMessageSeparator"
		separator.AnchorPoint = Vector2.new(0.5, 0)
		separator.Position = UDim2.new(0.5, 0, 0, 0)
		separator.Size = UDim2.new(1, -30, 0, 1)
		separator.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		separator.BackgroundTransparency = 0.91
		separator.BorderSizePixel = 0
		separator.Visible = false
		separator.ZIndex = 4
		separator.Parent = card

		local labels = {}
		local animationEntries = {}

		for _, glyph in ipairs(glyphLayout) do
			local targetPosition = UDim2.fromOffset(
				glyph.X,
				glyph.Y
			)

			local label: TextLabel? = nil
			if glyph.Text ~= " " and glyph.Text ~= "\t" then
				label = Instance.new("TextLabel")
				label.Name = "Glyph"
				label.BackgroundTransparency = 1
				label.BorderSizePixel = 0
				label.Position = UDim2.fromOffset(
					targetPosition.X.Offset,
					targetPosition.Y.Offset + Animation.LetterStartOffset
				)
				label.Size = UDim2.fromOffset(glyph.Width + 5, Appearance.LineHeight + 5)
				label.FontFace = FONT_FACE
				label.TextSize = Config.Font.Size
				label.Text = glyph.Text
				label.TextColor3 = Appearance.TextColor
				label.TextTransparency = 1
				label.TextStrokeTransparency = 1
				label.TextXAlignment = Enum.TextXAlignment.Left
				label.TextYAlignment = Enum.TextYAlignment.Center
				label.TextWrapped = false
				label.RichText = false
				label.ZIndex = 5
				label.Parent = card
				table.insert(labels, label)
			end

			table.insert(animationEntries, {
				Label = label,
				TargetPosition = targetPosition,
			})
		end

		local bubble = {
			Slot = slot,
			Shell = shell,
			Card = card,
			Tail = tail,
			TailClip = tailClip,
			TailRim = tailRim,
			TailGlow = tailGlow,
			Shadow = shadow,
			Glow = glow,
			Rim = rim,
			RimRunner = rimRunner,
			RimRunnerGradient = rimRunnerGradient,
			RimSweepTween = nil,
			GlowBreathTween = nil,
			RimBreathTween = nil,
			Labels = labels,
			Separator = separator,
			Width = width,
			BodyHeight = height,
			AssemblyHeight = assemblyHeight,
			Height = assemblyHeight,
			Group = group,
			Removing = false,
		}

		table.insert(state.Bubbles, bubble)
		table.insert(group.Bubbles, bubble)
		updateGroupVisuals(group)
		refreshLayer(state)

		-- SIGNATURE ENTRANCE - PARALLEL, NOT SERIAL
		-- The swing, traveling rim light, and character reveal all begin together.
		-- This keeps the visual identity while making the message readable immediately.
		local swingInfo = TweenInfo.new(
			Animation.SwingDuration,
			Animation.SwingEasingStyle,
			Animation.SwingEasingDirection
		)

		local swingTween = TweenService:Create(shell, swingInfo, {
			Rotation = 0,
			Position = UDim2.new(0.5, 0, 0, 0),
		})

		local groupedAtCreation = #group.Bubbles > 1
		TweenService:Create(card, swingInfo, {
			BackgroundTransparency = if groupedAtCreation then 1 else 0.04,
		}):Play()

		-- Bring the accent rim to life during the swing.
		TweenService:Create(glow, TweenInfo.new(
			Animation.GlowFadeDuration,
			Enum.EasingStyle.Quad,
			Enum.EasingDirection.Out
		), {
			Transparency = if groupedAtCreation then 1 else Appearance.GlowTransparency,
		}):Play()

		TweenService:Create(rim, TweenInfo.new(
			Animation.RimFadeDuration,
			Enum.EasingStyle.Quad,
			Enum.EasingDirection.Out
		), {
			Transparency = if groupedAtCreation then 1 else Appearance.RimTransparency,
		}):Play()

		TweenService:Create(tailGlow, TweenInfo.new(
			Animation.GlowFadeDuration,
			Enum.EasingStyle.Quad,
			Enum.EasingDirection.Out
		), {
			Transparency = Appearance.GlowTransparency,
		}):Play()

		TweenService:Create(tailRim, TweenInfo.new(
			Animation.RimFadeDuration,
			Enum.EasingStyle.Quad,
			Enum.EasingDirection.Out
		), {
			Transparency = Appearance.RimTransparency,
		}):Play()

		-- The traveling glint starts immediately alongside the swing.
		local individualSweepTween: Tween? = nil
		if not groupedAtCreation then
			rimRunner.Enabled = true
			rimRunnerGradient.Rotation = 0
			individualSweepTween = TweenService:Create(
				rimRunnerGradient,
				TweenInfo.new(
					Animation.RimSweepDuration,
					Enum.EasingStyle.Linear,
					Enum.EasingDirection.Out
				),
				{ Rotation = 360 }
			)
			bubble.RimSweepTween = individualSweepTween
			individualSweepTween:Play()
		else
			rimRunner.Enabled = false
		end

		-- Reveal begins at once. Long messages automatically use tighter staggering.
		local graphemeEntries = #animationEntries
		local letterStagger = math.clamp(
			(Animation.LetterStagger or 0.007)
				- math.max(0, graphemeEntries - 20)
					* (Animation.LetterStaggerReductionPerGrapheme or 0.000024),
			(Animation.LetterStaggerMin or 0.0042),
			(Animation.LetterStagger or 0.007)
		)

		task.spawn(function()
			local letterInfo = TweenInfo.new(
				Animation.LetterDuration,
				Enum.EasingStyle.Quint,
				Enum.EasingDirection.Out
			)

			-- Schedule each glyph against one clock instead of waiting once per glyph.
			-- Roblox task.wait resumes on Heartbeat, so this lets overdue glyphs catch
			-- up together rather than accidentally adding a full frame per character.
			local revealStart = os.clock()
			for index, entry in ipairs(animationEntries) do
				if bubble.Removing or not card.Parent then
					break
				end

				local revealAt = revealStart + (index - 1) * letterStagger
				local waitTime = revealAt - os.clock()
				if waitTime > 0 then
					task.wait(waitTime)
				end

				if bubble.Removing or not card.Parent then
					break
				end

				local label = entry.Label
				if label and label.Parent then
					TweenService:Create(label, letterInfo, {
						Position = entry.TargetPosition,
						TextTransparency = 0,
					}):Play()
				end
			end
		end)

		-- Swing concurrently with both the text reveal and rim sweep.
		swingTween:Play()

		-- After the rim glint finishes, settle into a restrained breathing effect.
		if individualSweepTween then
			task.spawn(function()
				local sweepState = individualSweepTween.Completed:Wait()
				if sweepState ~= Enum.PlaybackState.Completed
					or bubble.Removing
					or not card.Parent
				then
					return
				end

				-- A second message may have joined while the glint was running.
				if #group.Bubbles > 1 then
					if rimRunner.Parent then
						rimRunner.Enabled = false
					end
					return
				end

				if rimRunner.Parent then
					rimRunner.Enabled = false
				end

				local breathingInfo = TweenInfo.new(
					Animation.BreathingDuration,
					Enum.EasingStyle.Sine,
					Enum.EasingDirection.InOut,
					-1,
					true
				)

				bubble.GlowBreathTween = TweenService:Create(glow, breathingInfo, {
					Transparency = Animation.BreathingGlowTransparency,
				})
				bubble.RimBreathTween = TweenService:Create(rim, breathingInfo, {
					Transparency = Animation.BreathingRimTransparency,
				})

				bubble.GlowBreathTween:Play()
				bubble.RimBreathTween:Play()
			end)
		end

		local graphemeCount = #getGraphemes(displayText)
		local messageLifetime = math.clamp(
			Config.Limits.BaseBubbleLifetime + graphemeCount * Config.Limits.LifetimePerGrapheme,
			Config.Limits.BaseBubbleLifetime,
			Config.Limits.MaxBubbleLifetime
		)
		local groupHold = math.max(Animation.ConnectionWindow, messageLifetime)
		scheduleGroupExpiration(state, group, groupHold)
	end

	local function handleMessage(message: TextChatMessage)
		-- System messages and messages without a player TextSource are not bubbles.
		if not message.TextSource then
			return
		end

		-- MessageReceived normally provides the final server-processed result.
		if message.Status ~= Enum.TextChatMessageStatus.Success then
			return
		end

		-- TextChatMessage.Text is already filtered for the receiving user.
		local messageText = message.Text
		if typeof(messageText) ~= "string" or not messageText:match("%S") then
			return
		end

		local player = Players:GetPlayerByUserId(message.TextSource.UserId)
		if not player then
			return
		end

		local character = player.Character
		if not character then
			return
		end

		local anchor = findCharacterAnchor(character)
		if not anchor then
			local head = character:WaitForChild("Head", Limits.HeadWaitSeconds)
			if head and head:IsA("BasePart") then
				anchor = head
			else
				local root = character:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") then
					anchor = root
				end
			end
		end

		if not anchor or player.Character ~= character then
			return
		end

		local state = getLayer(player, character, anchor)
		createBubble(state, messageText)
	end

	local function watchPlayer(player: Player)
		local connections = {}
		table.insert(connections, player.CharacterAdded:Connect(function(character)
			attachIdentityForCharacter(player, character)
		end))
		table.insert(connections, player.CharacterRemoving:Connect(function(character)
			local state = layers[player]
			if state and state.Character == character then
				destroyLayer(state)
			end
			local identityState = identityLayers[player]
			if identityState and identityState.Character == character then
				destroyIdentityLayer(identityState)
			end
		end))
		playerConnections[player] = connections
		if player.Character then
			attachIdentityForCharacter(player, player.Character)
		end
	end

	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	Players.PlayerAdded:Connect(watchPlayer)

	Players.PlayerRemoving:Connect(function(player)
		local state = layers[player]
		if state then
			destroyLayer(state)
		end
		local identityState = identityLayers[player]
		if identityState then
			destroyIdentityLayer(identityState)
		end
		local connections = playerConnections[player]
		if connections then
			for _, connection in ipairs(connections) do
				connection:Disconnect()
			end
			playerConnections[player] = nil
		end
	end)

	-- Update the local player's preferred input badge and typing presence.
	startDeviceDetection()
	startTypingDetection()
	startPresenceDetection()
	createIdentitySettings()

	-- A single low-frequency distance updater fades identity plates without a per-player loop.
	local fadeAccumulator = 0
	RunService.Heartbeat:Connect(function(deltaTime)
		fadeAccumulator += deltaTime
		if fadeAccumulator < IdentityConfig.DistanceFadeUpdateInterval then
			return
		end
		fadeAccumulator = 0
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local cameraPosition = camera.CFrame.Position
		for _, state in pairs(identityLayers) do
			if state.Alive and state.Anchor and state.Anchor.Parent then
				local distance = (cameraPosition - state.Anchor.Position).Magnitude
				local alpha = math.clamp(
					(distance - IdentityConfig.DistanceFadeStart)
					/ math.max(1, IdentityConfig.DistanceFadeEnd - IdentityConfig.DistanceFadeStart),
					0,
					1
				)
				if math.abs(alpha - state.LastDistanceTransparency) > 0.025 then
					state.LastDistanceTransparency = alpha
					state.Canvas.GroupTransparency = alpha
				end
				state.Billboard.Enabled = distance < IdentityConfig.DistanceFadeEnd + 2
			end
		end
	end)

	TextChatService.MessageReceived:Connect(function(message)
		task.spawn(function()
			local success, errorMessage = pcall(handleMessage, message)
			if not success then
				context:Warn("Could not render a message: " .. tostring(errorMessage))
			end
		end)
	end)

	context:Log("Identity plate, metadata, typing, Sleepy/Spectral presence, and overhead chat initialized.")
end

return Module
