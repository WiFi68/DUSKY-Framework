--!nonstrict
-- DUSKY Notifications: MOI-inspired swing + typewriter presentation.
-- Install as ReplicatedStorage.Dusky.ClientModules.DuskyNotifications
-- Client-only ModuleScript.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")

local LOCAL_PLAYER = Players.LocalPlayer
local DEFAULT_DURATION = 4.5
local DEFAULT_CHARACTER_DELAY = 0.018
local MAX_VISIBLE = 4
local MAX_QUEUED = 30

-- Public defaults can be edited before Start() for framework-wide customization.
-- Ellipsis keeps cards fixed-size and stops the typewriter at the last visible character + ellipsis.
local DEFAULT_CONFIG = {
    TextOverflow = {
        Enabled = true,
        Mode = "Ellipsis", -- "Ellipsis", "Clip" (legacy no-ellipsis), or disabled
        MessageHeight = 38,
        Ellipsis = "…",
    },
}

local DuskyNotifications = { Config = DEFAULT_CONFIG }

local COLORS = {
    Background = Color3.fromRGB(26, 25, 32),
    Surface = Color3.fromRGB(39, 37, 47),
    Text = Color3.fromRGB(246, 243, 249),
    Muted = Color3.fromRGB(190, 184, 199),
    Track = Color3.fromRGB(255, 255, 255),
}

local TYPE_STYLES = {
    Info = {
        Accent = Color3.fromRGB(133, 184, 235),
        Glyph = "i",
    },
    Success = {
        Accent = Color3.fromRGB(124, 213, 159),
        Glyph = "✓",
    },
    Warning = {
        Accent = Color3.fromRGB(235, 190, 105),
        Glyph = "!",
    },
    Error = {
        Accent = Color3.fromRGB(231, 120, 132),
        Glyph = "×",
    },
}

local started = false
local startContext = nil
local screenGui = nil
local toastRoot = nil
local testPanelGui = nil
local viewportConnection = nil
local inputConnection = nil

local queue = {}
local live = {}
local visibleCount = 0
local nextId = 0
local draining = false

local function safeContextLog(message)
    if startContext and type(startContext.Log) == "function" then
        local ok = pcall(function()
            startContext:Log(message)
        end)
        if ok then
            return
        end
    end
    print("[DUSKY][CLIENT][NOTIFICATIONS] " .. tostring(message))
end

local function getStyle(notificationType)
    local normalized = string.lower(tostring(notificationType or "Info"))
    for key, style in pairs(TYPE_STYLES) do
        if string.lower(key) == normalized then
            return key, style
        end
    end
    return "Info", TYPE_STYLES.Info
end

local function make(className, properties, parent)
    local object = Instance.new(className)
    for property, value in pairs(properties or {}) do
        object[property] = value
    end
    object.Parent = parent
    return object
end

local function splitUtf8(text)
    local characters = {}
    local ok = pcall(function()
        local bytePosition = 1
        while bytePosition <= #text do
            local nextPosition = utf8.offset(text, 2, bytePosition)
            if not nextPosition then
                nextPosition = #text + 1
            end
            table.insert(characters, string.sub(text, bytePosition, nextPosition - 1))
            bytePosition = nextPosition
        end
    end)

    if not ok then
        table.clear(characters)
        for index = 1, #text do
            table.insert(characters, string.sub(text, index, index))
        end
    end

    return characters
end

local function updateRootWidth()
    if not toastRoot then
        return
    end

    local camera = workspace.CurrentCamera
    local viewportWidth = camera and camera.ViewportSize.X or 1280
    local width = math.max(220, math.min(360, viewportWidth - 28))
    toastRoot.Size = UDim2.new(0, width, 1, -100)
end

local function createGui()
    if screenGui and screenGui.Parent then
        return
    end

    if not LOCAL_PLAYER then
        error("DuskyNotifications must be required from a LocalScript/client ModuleScript context.")
    end

    local playerGui = LOCAL_PLAYER:WaitForChild("PlayerGui")

    screenGui = make("ScreenGui", {
        Name = "DuskyNotificationsGui",
        ResetOnSpawn = false,
        IgnoreGuiInset = true,
        DisplayOrder = 120,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    }, playerGui)

    toastRoot = make("Frame", {
        Name = "ToastStack",
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -16, 0, 72),
        Size = UDim2.new(0, 360, 1, -100),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ClipsDescendants = false,
    }, screenGui)

    make("UIListLayout", {
        Name = "StackLayout",
        FillDirection = Enum.FillDirection.Vertical,
        HorizontalAlignment = Enum.HorizontalAlignment.Right,
        VerticalAlignment = Enum.VerticalAlignment.Top,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 9),
    }, toastRoot)

    updateRootWidth()
    local camera = workspace.CurrentCamera
    if camera then
        viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateRootWidth)
    end
end

local function makeCard(item, layoutOrder)
    local style = item.Style

    local holder = make("Frame", {
        Name = "NotificationSlot_" .. tostring(item.Id),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        ClipsDescendants = false,
        LayoutOrder = layoutOrder,
    }, toastRoot)

    local card = make("Frame", {
        Name = "NotificationCard",
        BackgroundColor3 = COLORS.Background,
        BackgroundTransparency = 0.08,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        Position = UDim2.new(0, 390, 0, 0),
        Rotation = 9,
        ClipsDescendants = true,
    }, holder)

    make("UICorner", {
        CornerRadius = UDim.new(0, 13),
    }, card)

    make("UIStroke", {
        Color = style.Accent,
        Transparency = 0.52,
        Thickness = 1,
    }, card)

    make("UIPadding", {
        PaddingTop = UDim.new(0, 11),
        PaddingBottom = UDim.new(0, 10),
        PaddingLeft = UDim.new(0, 12),
        PaddingRight = UDim.new(0, 12),
    }, card)

    local content = make("Frame", {
        Name = "Content",
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        ClipsDescendants = true,
    }, card)

    make("UIListLayout", {
        FillDirection = Enum.FillDirection.Vertical,
        HorizontalAlignment = Enum.HorizontalAlignment.Left,
        VerticalAlignment = Enum.VerticalAlignment.Top,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 6),
    }, content)

    local header = make("Frame", {
        Name = "Header",
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 25),
        LayoutOrder = 1,
        ClipsDescendants = true,
    }, content)

    local iconBadge = make("Frame", {
        Name = "TypeIcon",
        BackgroundColor3 = style.Accent,
        BackgroundTransparency = 0.84,
        BorderSizePixel = 0,
        Size = UDim2.fromOffset(24, 24),
        Position = UDim2.fromOffset(0, 0),
    }, header)
    make("UICorner", {
        CornerRadius = UDim.new(0, 7),
    }, iconBadge)
    make("TextLabel", {
        Name = "Glyph",
        BackgroundTransparency = 1,
        Size = UDim2.fromScale(1, 1),
        Font = Enum.Font.GothamBold,
        Text = item.Icon or style.Glyph,
        TextColor3 = style.Accent,
        TextSize = 16,
        TextXAlignment = Enum.TextXAlignment.Center,
        TextYAlignment = Enum.TextYAlignment.Center,
    }, iconBadge)

    make("TextLabel", {
        Name = "Title",
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(32, 0),
        Size = UDim2.new(1, -66, 1, 0),
        Font = Enum.Font.GothamSemibold,
        Text = item.Title,
        TextColor3 = COLORS.Text,
        TextSize = 14,
        TextTruncate = Enum.TextTruncate.AtEnd,
        TextWrapped = false,
        ClipsDescendants = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
    }, header)

    local closeButton = make("TextButton", {
        Name = "Dismiss",
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, 0, 0, 0),
        Size = UDim2.fromOffset(24, 24),
        BackgroundColor3 = COLORS.Surface,
        BackgroundTransparency = 0.35,
        BorderSizePixel = 0,
        AutoButtonColor = true,
        Font = Enum.Font.Gotham,
        Text = "×",
        TextColor3 = COLORS.Muted,
        TextSize = 18,
    }, header)
    make("UICorner", {
        CornerRadius = UDim.new(1, 0),
    }, closeButton)

    local overflowConfig = DuskyNotifications.Config
        and DuskyNotifications.Config.TextOverflow
        or DEFAULT_CONFIG.TextOverflow
    local overflowMode = string.lower(tostring(overflowConfig.Mode or "Ellipsis"))
    local clipOverflow = overflowConfig.Enabled ~= false
        and (overflowMode == "clip" or overflowMode == "ellipsis")
    local messageHeight = math.max(18, tonumber(overflowConfig.MessageHeight) or 38)

    local body = make("TextLabel", {
        Name = "Message",
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Size = clipOverflow and UDim2.new(1, 0, 0, messageHeight) or UDim2.new(1, 0, 0, 0),
        AutomaticSize = clipOverflow and Enum.AutomaticSize.None or Enum.AutomaticSize.Y,
        Font = Enum.Font.Gotham,
        Text = "",
        TextColor3 = COLORS.Muted,
        TextSize = 13,
        TextWrapped = true,
        TextTruncate = Enum.TextTruncate.None,
        ClipsDescendants = clipOverflow,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        LayoutOrder = 2,
    }, content)

    local progressTrack = make("Frame", {
        Name = "LifetimeTrack",
        BackgroundColor3 = COLORS.Track,
        BackgroundTransparency = 0.88,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 2),
        LayoutOrder = 3,
    }, content)
    make("UICorner", {
        CornerRadius = UDim.new(1, 0),
    }, progressTrack)

    local progressFill = make("Frame", {
        Name = "Fill",
        BackgroundColor3 = style.Accent,
        BorderSizePixel = 0,
        Size = UDim2.fromScale(1, 1),
    }, progressTrack)
    make("UICorner", {
        CornerRadius = UDim.new(1, 0),
    }, progressFill)

    closeButton.Activated:Connect(function()
        item.Cancelled = true
    end)

    return holder, card, body, progressFill
end

local function getOverflowConfig()
    return (DuskyNotifications.Config and DuskyNotifications.Config.TextOverflow)
        or DEFAULT_CONFIG.TextOverflow
end

local function textFitsInLabel(label, text, width, height)
    local ok, measured = pcall(function()
        return TextService:GetTextSize(
            text,
            label.TextSize,
            label.Font,
            Vector2.new(width, 100000)
        )
    end)

    if not ok or typeof(measured) ~= "Vector2" then
        return false
    end

    return measured.X <= width + 1 and measured.Y <= height + 1
end

local function getConservativeCharacterLimit(label, width, height)
    -- TextService measurements can differ slightly from the final TextLabel layout.
    -- This conservative cap is a second guard so very long subtitles can never
    -- continue typing invisible characters behind a clipped viewport.
    local fontSize = math.max(8, tonumber(label.TextSize) or 13)
    local estimatedCharacterWidth = math.max(5, fontSize * 0.57)
    local estimatedLineHeight = math.max(12, fontSize * 1.2)
    local estimatedLines = math.max(1, math.floor((height + 1) / estimatedLineHeight))
    local estimate = math.floor((width / estimatedCharacterWidth) * estimatedLines * 0.88)
    return math.max(1, estimate)
end

local function getMessageForDisplay(label, message)
    local overflowConfig = getOverflowConfig()
    local enabled = overflowConfig.Enabled ~= false
    local mode = string.lower(tostring(overflowConfig.Mode or "Ellipsis"))

    if not enabled or mode ~= "ellipsis" or message == "" then
        return message, false
    end

    -- Wait briefly for Roblox UI layout to resolve before measuring the real
    -- message viewport. The card has already completed its swing-in animation.
    for _ = 1, 6 do
        if label.AbsoluteSize.X > 0 and label.AbsoluteSize.Y > 0 then
            break
        end
        RunService.Heartbeat:Wait()
    end

    local width = math.max(1, label.AbsoluteSize.X)
    local height = math.max(1, label.AbsoluteSize.Y)
    local characters = splitUtf8(message)
    local safeCharacterLimit = getConservativeCharacterLimit(label, width, height)

    if #characters <= safeCharacterLimit
        and textFitsInLabel(label, message, width, height) then
        return message, false
    end

    local ellipsis = tostring(overflowConfig.Ellipsis or "…")
    if ellipsis == "" then
        ellipsis = "…"
    end

    local function candidateFor(prefixLength)
        local prefix = prefixLength > 0
            and table.concat(characters, "", 1, prefixLength)
            or ""
        return prefix .. ellipsis
    end

    -- Bound the search with the conservative cap as well as measured text size.
    -- This protects against TextService reporting a fitting size when the final
    -- wrapped TextLabel would still clip the tail of a very long message.
    local low = 0
    local high = math.min(#characters, safeCharacterLimit)
    local best = 0

    while low <= high do
        local middle = math.floor((low + high) / 2)
        local candidate = candidateFor(middle)

        if textFitsInLabel(label, candidate, width, height) then
            best = middle
            low = middle + 1
        else
            high = middle - 1
        end
    end

    return candidateFor(best), true
end

local function typeMessage(label, message, characterDelay, item)
    if message == "" then
        return
    end

    local displayMessage, truncated = getMessageForDisplay(label, message)
    item.DisplayMessage = displayMessage
    item.MessageTruncated = truncated

    local characters = splitUtf8(displayMessage)
    if #characters == 0 then
        label.Text = ""
        return
    end

    if characterDelay <= 0 then
        label.Text = displayMessage
        return
    end

    local output = table.create(#characters)
    local finalIndex = #characters

    for index, character in ipairs(characters) do
        if item.Cancelled then
            return
        end

        output[index] = character
        label.Text = table.concat(output)

        -- When truncated, the final character is the ellipsis. Stop the subtitle
        -- typewriter immediately on that character; never continue through the
        -- original source message behind the clipped viewport.
        if truncated and index == finalIndex then
            break
        end

        if index < finalIndex then
            task.wait(characterDelay)
        end
    end
end

local function playToast(item, layoutOrder)
    local holder, card, body, progressFill = makeCard(item, layoutOrder)
    item.Holder = holder

    local enterTween = TweenService:Create(
        card,
        TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
        {
            Position = UDim2.new(0, 0, 0, 0),
            Rotation = 0,
        }
    )
    enterTween:Play()
    enterTween.Completed:Wait()

    if not item.Cancelled then
        typeMessage(body, item.Message, item.CharacterDelay, item)
    end

    if not item.Cancelled and item.Duration > 0 then
        local progressTween = TweenService:Create(
            progressFill,
            TweenInfo.new(item.Duration, Enum.EasingStyle.Linear, Enum.EasingDirection.Out),
            { Size = UDim2.new(0, 0, 1, 0) }
        )
        progressTween:Play()

        local elapsed = 0
        while elapsed < item.Duration and not item.Cancelled do
            local step = math.min(0.05, item.Duration - elapsed)
            task.wait(step)
            elapsed += step
        end
    elseif not item.Cancelled then
        while not item.Cancelled do
            task.wait(0.1)
        end
    end

    if card and card.Parent then
        local exitTween = TweenService:Create(
            card,
            TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
            {
                Position = UDim2.new(0, 390, 0, 0),
                Rotation = -8,
            }
        )
        exitTween:Play()
        exitTween.Completed:Wait()
    end

    if holder then
        holder:Destroy()
    end

    live[item.Id] = nil
end

local function drainQueue()
    if draining or not started then
        return
    end
    draining = true

    while started and visibleCount < MAX_VISIBLE and #queue > 0 do
        local item = table.remove(queue, 1)
        visibleCount += 1
        task.spawn(function()
            local ok, err = xpcall(function()
                playToast(item, item.Id)
            end, debug.traceback)

            if not ok then
                warn("[DUSKY][NOTIFICATIONS] Toast error: " .. tostring(err))
                if item.Holder then
                    item.Holder:Destroy()
                end
                live[item.Id] = nil
            end

            visibleCount = math.max(0, visibleCount - 1)
            drainQueue()
        end)
    end

    draining = false
end

local function createTestPanel()
    if not RunService:IsStudio() or testPanelGui or not screenGui then
        return
    end

    testPanelGui = make("Frame", {
        Name = "DuskyNotificationTests",
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 14, 1, -14),
        Size = UDim2.fromOffset(190, 244),
        BackgroundColor3 = COLORS.Background,
        BackgroundTransparency = 0.04,
        BorderSizePixel = 0,
        Visible = false,
    }, screenGui)
    make("UICorner", { CornerRadius = UDim.new(0, 12) }, testPanelGui)
    make("UIStroke", {
        Color = Color3.fromRGB(104, 97, 117),
        Transparency = 0.55,
        Thickness = 1,
    }, testPanelGui)
    make("UIPadding", {
        PaddingTop = UDim.new(0, 10),
        PaddingBottom = UDim.new(0, 10),
        PaddingLeft = UDim.new(0, 10),
        PaddingRight = UDim.new(0, 10),
    }, testPanelGui)

    make("TextLabel", {
        Name = "Heading",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 24),
        Font = Enum.Font.GothamBold,
        Text = "DUSKY NOTIFICATIONS",
        TextColor3 = COLORS.Text,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, testPanelGui)

    local buttons = make("Frame", {
        Name = "Buttons",
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(0, 31),
        Size = UDim2.new(1, 0, 1, -31),
    }, testPanelGui)
    make("UIListLayout", {
        FillDirection = Enum.FillDirection.Vertical,
        Padding = UDim.new(0, 5),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, buttons)

    local samples = {
        { Type = "Info", Title = "Information", Message = "This is an informational notification." },
        { Type = "Success", Title = "Checkpoint reached!", Message = "Your progress has been saved." },
        { Type = "Warning", Title = "Careful!", Message = "You're approaching a restricted area." },
        { Type = "Error", Title = "Action failed", Message = "Something went wrong. Please try again." },
        {
            Type = "Info",
            Title = "A deliberately very long notification title that should be clipped",
            Message = table.concat({
                "This is a deliberately overlong notification message used to verify that DUSKY keeps the notification card at its normal fixed size.",
                "The subtitle should type only the fitting prefix, type one final ellipsis, and stop immediately.",
                "It must never keep typing hidden characters after the ellipsis.",
            }, " "),
        },
    }

    for index, sample in ipairs(samples) do
        local style = TYPE_STYLES[sample.Type]
        local button = make("TextButton", {
            Name = index == 5 and "LongTextTest" or (sample.Type .. "Test"),
            BackgroundColor3 = COLORS.Surface,
            BackgroundTransparency = 0.08,
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 0, 31),
            AutoButtonColor = true,
            Font = Enum.Font.GothamMedium,
            Text = index == 5 and "LONG TEXT TEST" or sample.Type,
            TextColor3 = style.Accent,
            TextSize = 12,
            LayoutOrder = index,
        }, buttons)
        make("UICorner", { CornerRadius = UDim.new(0, 7) }, button)
        button.Activated:Connect(function()
            DuskyNotifications.Notify({
                Title = sample.Title,
                Message = sample.Message,
                Type = sample.Type,
                Duration = 4.5,
            })
        end)
    end

    local toggle = make("TextButton", {
        Name = "TestPanelToggle",
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 14, 1, -14),
        Size = UDim2.fromOffset(124, 29),
        BackgroundColor3 = COLORS.Background,
        BackgroundTransparency = 0.04,
        BorderSizePixel = 0,
        AutoButtonColor = true,
        Font = Enum.Font.GothamSemibold,
        Text = "DUSKY TESTS  [F7]",
        TextColor3 = COLORS.Text,
        TextSize = 10,
    }, screenGui)
    make("UICorner", { CornerRadius = UDim.new(0, 8) }, toggle)
    make("UIStroke", {
        Color = Color3.fromRGB(104, 97, 117),
        Transparency = 0.6,
        Thickness = 1,
    }, toggle)

    toggle.Activated:Connect(function()
        testPanelGui.Visible = not testPanelGui.Visible
    end)

    inputConnection = UserInputService.InputBegan:Connect(function(input, gameProcessed)
        if gameProcessed then
            return
        end
        if input.KeyCode == Enum.KeyCode.F7 and testPanelGui then
            testPanelGui.Visible = not testPanelGui.Visible
        end
    end)
end

function DuskyNotifications.Start(context)
    if started then
        return true
    end

    startContext = context
    createGui()
    started = true
    createTestPanel()
    local overflowConfig = DuskyNotifications.Config
        and DuskyNotifications.Config.TextOverflow
        or DEFAULT_CONFIG.TextOverflow
    safeContextLog(
        "Notifications initialized (MOI-style swing + "
            .. "ellipsis-terminating typewriter renderer; text overflow: "
            .. tostring(overflowConfig.Mode or "Ellipsis")
            .. ")."
    )
    return true
end

function DuskyNotifications.Notify(options)
    if type(options) ~= "table" then
        error("DuskyNotifications.Notify expects an options table.", 2)
    end

    if not started then
        DuskyNotifications.Start()
    end

    nextId += 1
    local normalizedType, style = getStyle(options.Type)
    local duration = tonumber(options.Duration)
    if duration == nil then
        duration = DEFAULT_DURATION
    end
    duration = math.max(0, duration)

    local characterDelay = tonumber(options.CharacterDelay)
    if characterDelay == nil then
        characterDelay = DEFAULT_CHARACTER_DELAY
    end
    characterDelay = math.max(0, math.min(0.12, characterDelay))

    local item = {
        Id = nextId,
        Type = normalizedType,
        Style = style,
        Icon = options.Icon ~= nil and tostring(options.Icon) or nil,
        Title = tostring(options.Title or "Notification"),
        Message = tostring(options.Message or ""),
        Duration = duration,
        CharacterDelay = characterDelay,
        Cancelled = false,
        Priority = tonumber(options.Priority) or 0,
    }

    if #queue >= MAX_QUEUED then
        local discarded = table.remove(queue, 1)
        if discarded then
            discarded.Cancelled = true
            live[discarded.Id] = nil
        end
        warn("[DUSKY][NOTIFICATIONS] Queue limit reached; discarded the oldest queued notification.")
    end

    table.insert(queue, item)
    live[item.Id] = item
    drainQueue()
    return item.Id
end

function DuskyNotifications.ClearAll()
    table.clear(queue)
    for _, item in pairs(live) do
        item.Cancelled = true
    end
    -- Queued entries have no worker to remove them later. Clear the registry too.
    table.clear(live)
end

function DuskyNotifications.Stop()
    DuskyNotifications.ClearAll()
    started = false

    if viewportConnection then
        viewportConnection:Disconnect()
        viewportConnection = nil
    end
    if inputConnection then
        inputConnection:Disconnect()
        inputConnection = nil
    end
    if screenGui then
        screenGui:Destroy()
    end

    screenGui = nil
    toastRoot = nil
    testPanelGui = nil
    startContext = nil
    visibleCount = 0
end

return DuskyNotifications
