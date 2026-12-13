--!strict
-- DUSKY TEXT ENGINE
-- Reusable client-side text playback for Roblox text GUI objects.

local TextEngine = {}

type TextTarget = TextLabel | TextButton | TextBox

type TypewriterOptions = {
    CharacterDelay: number?,
    StartDelay: number?,
    OnComplete: (() -> ())?,
}

type Playback = {
    Target: TextTarget,
    Status: string,
    Cancel: (Playback, boolean?) -> boolean,
    Wait: (Playback) -> string,
}

local DEFAULT_CHARACTER_DELAY = 0.025
local defaultCharacterDelay = DEFAULT_CHARACTER_DELAY
local activePlaybacks: { [TextTarget]: Playback } = {}
local initialized = false

local PlaybackMethods = {}
PlaybackMethods.__index = PlaybackMethods

local function assertTextTarget(target: any): TextTarget
    if typeof(target) ~= "Instance"
        or not (
            target:IsA("TextLabel")
            or target:IsA("TextButton")
            or target:IsA("TextBox")
        )
    then
        error("DUSKY Text Engine expected a TextLabel, TextButton, or TextBox.", 3)
    end

    return target :: TextTarget
end

local function countGraphemes(value: string): number
    local count = 0

    for _firstByte, _lastByte in utf8.graphemes(value) do
        count += 1
    end

    return count
end

local function clearPlayback(playback: Playback)
    if activePlaybacks[playback.Target] == playback then
        activePlaybacks[playback.Target] = nil
    end
end

function PlaybackMethods.Cancel(self: Playback, revealText: boolean?): boolean
    if self.Status ~= "Playing" then
        return false
    end

    self.Status = "Cancelled"
    clearPlayback(self)

    if revealText ~= false then
        pcall(function()
            self.Target.MaxVisibleGraphemes = -1
        end)
    end

    return true
end

function PlaybackMethods.Wait(self: Playback): string
    while self.Status == "Playing" do
        task.wait()
    end

    return self.Status
end

function TextEngine.SetText(target: Instance, text: string)
    local textTarget = assertTextTarget(target)
    local existing = activePlaybacks[textTarget]

    if existing then
        existing:Cancel(false)
    end

    textTarget.Text = text
    textTarget.MaxVisibleGraphemes = -1
end

function TextEngine.Typewrite(
    target: Instance,
    text: string,
    options: TypewriterOptions?
): Playback
    local textTarget = assertTextTarget(target)
    local settings = options or {}

    local characterDelay = settings.CharacterDelay
    if characterDelay == nil then
        characterDelay = defaultCharacterDelay
    end

    local startDelay = settings.StartDelay or 0

    if characterDelay ~= characterDelay or characterDelay == math.huge then
        error("CharacterDelay must be a finite number.", 2)
    end
    if startDelay ~= startDelay or startDelay == math.huge then
        error("StartDelay must be a finite number.", 2)
    end
    if settings.OnComplete ~= nil and type(settings.OnComplete) ~= "function" then
        error("OnComplete must be a function when provided.", 2)
    end

    characterDelay = math.max(0, characterDelay)
    startDelay = math.max(0, startDelay)

    local existing = activePlaybacks[textTarget]
    if existing then
        existing:Cancel(false)
    end

    textTarget.Text = text
    textTarget.MaxVisibleGraphemes = 0

    local playback = setmetatable({
        Target = textTarget,
        Status = "Playing",
    }, PlaybackMethods) :: Playback

    activePlaybacks[textTarget] = playback

    task.spawn(function()
        local ok, err = xpcall(function()
            if startDelay > 0 then
                task.wait(startDelay)
            end

            if playback.Status ~= "Playing" or activePlaybacks[textTarget] ~= playback then
                return
            end

            local graphemeCount = countGraphemes(textTarget.ContentText)

            for graphemeIndex = 1, graphemeCount do
                if playback.Status ~= "Playing" or activePlaybacks[textTarget] ~= playback then
                    return
                end

                if characterDelay > 0 then
                    task.wait(characterDelay)
                end

                if playback.Status ~= "Playing" or activePlaybacks[textTarget] ~= playback then
                    return
                end

                textTarget.MaxVisibleGraphemes = graphemeIndex
            end

            if playback.Status ~= "Playing" then
                return
            end

            textTarget.MaxVisibleGraphemes = -1
            playback.Status = "Completed"
            clearPlayback(playback)

            if settings.OnComplete then
                local callbackOk, callbackError = pcall(settings.OnComplete)
                if not callbackOk then
                    warn("[DUSKY][TEXT ENGINE] OnComplete callback failed: " .. tostring(callbackError))
                end
            end
        end, debug.traceback)

        if not ok then
            playback.Status = "Failed"
            clearPlayback(playback)
            pcall(function()
                textTarget.MaxVisibleGraphemes = -1
            end)
            warn("[DUSKY][TEXT ENGINE] Typewriter playback failed: " .. tostring(err))
        end
    end)

    return playback
end

function TextEngine.Cancel(target: Instance, revealText: boolean?): boolean
    local textTarget = assertTextTarget(target)
    local playback = activePlaybacks[textTarget]

    if not playback then
        return false
    end

    return playback:Cancel(revealText)
end

function TextEngine.Start(context: any)
    if initialized then
        context:Log("Text Engine was already initialized.")
        return
    end

    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local duskyFolder = ReplicatedStorage:WaitForChild("Dusky")
    local shared = duskyFolder:WaitForChild("Shared")
    local frameworkConfig = require(shared:WaitForChild("DuskyConfig"))
    local engineConfig = frameworkConfig.TextEngine or {}

    local configuredDelay = engineConfig.DefaultCharacterDelay
    if typeof(configuredDelay) == "number"
        and configuredDelay == configuredDelay
        and configuredDelay ~= math.huge
    then
        defaultCharacterDelay = math.max(0, configuredDelay)
    end

    initialized = true
    context:Log(("Text Engine initialized (default character delay: %.3fs)."):format(defaultCharacterDelay))
end

return TextEngine
