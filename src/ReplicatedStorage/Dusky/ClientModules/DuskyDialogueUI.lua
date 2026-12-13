--!strict
-- DUSKY DIALOGUE UI
-- Runtime-created, responsive dialogue presentation. No prebuilt assets required.

local TweenService = game:GetService("TweenService")

local DialogueUI = {}
local Controller = {}
Controller.__index = Controller

local COLORS = {
    Overlay = Color3.fromRGB(8, 8, 12),
    Panel = Color3.fromRGB(24, 23, 31),
    PanelBorder = Color3.fromRGB(82, 78, 98),
    Accent = Color3.fromRGB(160, 133, 224),
    Text = Color3.fromRGB(245, 242, 250),
    Muted = Color3.fromRGB(181, 175, 193),
    Choice = Color3.fromRGB(43, 40, 54),
    ChoiceHover = Color3.fromRGB(58, 52, 75),
}

local function createObject(className: string, name: string, parent: Instance, properties: {[string]: any}?): Instance
    local object = Instance.new(className)
    object.Name = name

    for property, value in pairs(properties or {}) do
        (object :: any)[property] = value
    end

    object.Parent = parent
    return object
end

local function createLabel(name: string, parent: Instance, properties: {[string]: any}): TextLabel
    return createObject("TextLabel", name, parent, properties) :: TextLabel
end

local function createButton(name: string, parent: Instance, properties: {[string]: any}): TextButton
    return createObject("TextButton", name, parent, properties) :: TextButton
end

function DialogueUI.Create(playerGui: PlayerGui, textEngine: any, settings: {[string]: any}?)
    local config = settings or {}
    local self = setmetatable({}, Controller)

    self._textEngine = textEngine
    self._allowSkip = config.AllowSkip ~= false
    self._dimBackground = config.DimBackground ~= false
    self._playback = nil
    self._typing = false
    self._destroyed = false
    self._generation = 0
    self._onAdvance = nil
    self._onChoice = nil
    self._currentChoices = {}
    self._choiceButtons = {}

    local existingGui = playerGui:FindFirstChild("DUSKYDialogue")
    if existingGui then
        existingGui:Destroy()
    end

    local screenGui = createObject("ScreenGui", "DUSKYDialogue", playerGui, {
        ResetOnSpawn = false,
        IgnoreGuiInset = true,
        DisplayOrder = 40,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    }) :: ScreenGui
    self.Gui = screenGui

    local overlay = createObject("Frame", "Overlay", screenGui, {
        BackgroundColor3 = COLORS.Overlay,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Size = UDim2.fromScale(1, 1),
        Visible = self._dimBackground,
        ZIndex = 1,
    }) :: Frame
    self.Overlay = overlay

    local panel = createObject("Frame", "DialoguePanel", screenGui, {
        AnchorPoint = Vector2.new(0.5, 1),
        Position = UDim2.new(0.5, 0, 1, -24),
        Size = UDim2.new(0.9, 0, 0, 230),
        BackgroundColor3 = COLORS.Panel,
        BorderSizePixel = 0,
        ClipsDescendants = false,
        ZIndex = 2,
    }) :: Frame
    self.Panel = panel

    createObject("UISizeConstraint", "ResponsiveConstraint", panel, {
        MinSize = Vector2.new(280, 210),
        MaxSize = Vector2.new(960, 320),
    })

    createObject("UICorner", "PanelCorner", panel, {
        CornerRadius = UDim.new(0, 14),
    })

    createObject("UIStroke", "PanelStroke", panel, {
        Color = COLORS.PanelBorder,
        Thickness = 1,
        Transparency = 0.15,
    })

    createObject("Frame", "AccentBar", panel, {
        BackgroundColor3 = COLORS.Accent,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(0, 18),
        Size = UDim2.new(0, 4, 1, -36),
        ZIndex = 3,
    })

    local portrait = createObject("ImageLabel", "Portrait", panel, {
        BackgroundColor3 = COLORS.Choice,
        BackgroundTransparency = 0,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(24, 68),
        Size = UDim2.fromOffset(84, 84),
        ScaleType = Enum.ScaleType.Crop,
        Visible = false,
        ZIndex = 4,
    }) :: ImageLabel
    self.Portrait = portrait

    createObject("UICorner", "PortraitCorner", portrait, {
        CornerRadius = UDim.new(0, 10),
    })

    local speaker = createLabel("Speaker", panel, {
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(26, 20),
        Size = UDim2.new(1, -52, 0, 24),
        Font = Enum.Font.GothamBold,
        Text = "DUSKY",
        TextColor3 = COLORS.Accent,
        TextSize = 16,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
        ZIndex = 4,
    })
    self.Speaker = speaker

    local body = createLabel("DialogueText", panel, {
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(26, 54),
        Size = UDim2.new(1, -52, 0, 112),
        Font = Enum.Font.Gotham,
        Text = "",
        TextColor3 = COLORS.Text,
        TextSize = 17,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        RichText = true,
        ZIndex = 4,
    })
    self.Body = body

    local choices = createObject("ScrollingFrame", "Choices", panel, {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(26, 164),
        Size = UDim2.new(1, -52, 0, 100),
        CanvasSize = UDim2.fromOffset(0, 0),
        ScrollBarThickness = 4,
        ScrollBarImageColor3 = COLORS.Accent,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        Visible = false,
        ZIndex = 4,
    }) :: ScrollingFrame
    self.Choices = choices

    createObject("UIListLayout", "ChoiceLayout", choices, {
        FillDirection = Enum.FillDirection.Vertical,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 6),
    })

    local continueButton = createButton("Continue", panel, {
        AnchorPoint = Vector2.new(1, 1),
        Position = UDim2.new(1, -22, 1, -14),
        Size = UDim2.fromOffset(136, 34),
        BackgroundColor3 = COLORS.Accent,
        BorderSizePixel = 0,
        Font = Enum.Font.GothamBold,
        Text = "Skip  ›",
        TextColor3 = Color3.fromRGB(22, 18, 30),
        TextSize = 13,
        AutoButtonColor = true,
        Visible = self._allowSkip,
        ZIndex = 5,
    })
    self.ContinueButton = continueButton

    createObject("UICorner", "ContinueCorner", continueButton, {
        CornerRadius = UDim.new(0, 8),
    })

    local hint = createLabel("Hint", panel, {
        BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 26, 1, -20),
        Size = UDim2.new(1, -180, 0, 22),
        Font = Enum.Font.Gotham,
        Text = "DUSKY  •  Dialogue",
        TextColor3 = COLORS.Muted,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 4,
    })
    self.Hint = hint

    self._continueConnection = continueButton.Activated:Connect(function()
        if self._destroyed then
            return
        end

        if self._typing then
            if self._allowSkip then
                if self._playback then
                    self._playback:Cancel(true)
                end
                self:_finishTyping(self._generation)
            end
            return
        end

        if self._onAdvance then
            self._onAdvance()
        end
    end)

    self._shown = false
    return self
end

function Controller:_clearChoices()
    for _, button in ipairs(self._choiceButtons) do
        button:Destroy()
    end
    table.clear(self._choiceButtons)
    self.Choices.Visible = false
    self.Choices.CanvasPosition = Vector2.zero
    self.Choices.CanvasSize = UDim2.fromOffset(0, 0)
end

function Controller:_showChoices(choices: {any})
    self:_clearChoices()

    for index, choice in ipairs(choices) do
        local button = createButton("Choice_" .. tostring(index), self.Choices, {
            Size = UDim2.new(1, -8, 0, 36),
            BackgroundColor3 = COLORS.Choice,
            BorderSizePixel = 0,
            Font = Enum.Font.GothamMedium,
            Text = tostring(choice.Text),
            TextColor3 = COLORS.Text,
            TextSize = 14,
            TextWrapped = true,
            AutoButtonColor = true,
            LayoutOrder = index,
            ZIndex = 5,
        })

        createObject("UICorner", "ChoiceCorner", button, {
            CornerRadius = UDim.new(0, 7),
        })

        button.Activated:Connect(function()
            if self._destroyed or self._typing then
                return
            end
            if self._onChoice then
                self._onChoice(choice)
            end
        end)

        table.insert(self._choiceButtons, button)
    end

    self.Choices.CanvasSize = UDim2.fromOffset(0, #choices * 42)
    self.Choices.Visible = #choices > 0
end

function Controller:_finishTyping(generation: number)
    if self._destroyed or generation ~= self._generation then
        return
    end

    self._typing = false
    self._playback = nil

    if #self._currentChoices > 0 then
        self.ContinueButton.Visible = false
        self:_showChoices(self._currentChoices)
    else
        self.Choices.Visible = false
        self.ContinueButton.Text = "Continue  ›"
        self.ContinueButton.Visible = true
    end
end

function Controller:ShowNode(node: {[string]: any}, onAdvance: () -> (), onChoice: (any) -> ())
    if self._destroyed then
        return
    end

    self._generation += 1
    local generation = self._generation

    if self._playback then
        self._playback:Cancel(false)
        self._playback = nil
    end

    self._onAdvance = onAdvance
    self._onChoice = onChoice
    self._currentChoices = node.Choices or {}
    self:_clearChoices()

    self.Speaker.Text = node.Speaker or "Unknown"
    self.Body.Text = ""
    self.Portrait.Image = node.Portrait or ""
    self.Portrait.Visible = type(node.Portrait) == "string" and node.Portrait ~= ""

    local contentLeft = if self.Portrait.Visible then 124 else 26
    self.Speaker.Position = UDim2.fromOffset(contentLeft, 20)
    self.Speaker.Size = UDim2.new(1, -(contentLeft + 26), 0, 24)
    self.Body.Position = UDim2.fromOffset(contentLeft, 54)
    self.Body.Size = UDim2.new(1, -(contentLeft + 26), 0, if #self._currentChoices > 0 then 94 else 116)
    self.Choices.Position = UDim2.fromOffset(contentLeft, 158)
    self.Choices.Size = UDim2.new(1, -(contentLeft + 26), 0, 104)
    self.Panel.Size = UDim2.new(0.9, 0, 0, if #self._currentChoices > 0 then 300 else 230)

    self._typing = true
    self.ContinueButton.Text = "Skip  ›"
    self.ContinueButton.Visible = self._allowSkip

    self.Panel.Visible = true
    self.Overlay.Visible = self._dimBackground

    if not self._shown then
        self._shown = true
        self.Panel.Position = UDim2.new(0.5, 0, 1, 20)
        TweenService:Create(self.Panel, TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
            Position = UDim2.new(0.5, 0, 1, -24),
        }):Play()

        if self._dimBackground then
            TweenService:Create(self.Overlay, TweenInfo.new(0.2), {
                BackgroundTransparency = 0.48,
            }):Play()
        end
    end

    local ok, playbackOrError = pcall(function()
        return self._textEngine.Typewrite(self.Body, node.Text, {
            CharacterDelay = node.CharacterDelay,
            StartDelay = node.StartDelay or 0,
            OnComplete = function()
                self:_finishTyping(generation)
            end,
        })
    end)

    if not ok then
        self._typing = false
        self.ContinueButton.Visible = true
        self.ContinueButton.Text = "Continue  ›"
        warn("[DUSKY][DIALOGUE UI] Could not start text playback: " .. tostring(playbackOrError))
        self.Body.Text = node.Text
        return
    end

    self._playback = playbackOrError
end

function Controller:Destroy()
    if self._destroyed then
        return
    end

    self._destroyed = true
    self._generation += 1

    if self._playback then
        self._playback:Cancel(false)
        self._playback = nil
    end

    if self._continueConnection then
        self._continueConnection:Disconnect()
        self._continueConnection = nil
    end

    if self.Gui and self.Gui.Parent then
        self.Gui:Destroy()
    end
end

return DialogueUI
