--!strict
-- DUSKY DIALOGUE
-- Client-side conversation flow, node progression, choices, and session lifecycle.

local Dialogue = {}

type DialogueDefinition = {
    StartNode: string?,
    Nodes: {[string]: any},
}

type PlayOptions = {
    OnEnd: ((string, any) -> ())?,
    OnNodeChanged: ((string, any) -> ())?,
}

type Session = {
    Status: string,
    Reason: string?,
    CurrentNode: string?,
    Stop: (Session, string?) -> boolean,
    Wait: (Session) -> string,
    GetStatus: (Session) -> string,
}

local SessionMethods = {}
SessionMethods.__index = SessionMethods

local initialized = false
local enabled = false
local playerGui: PlayerGui? = nil
local textEngine: any = nil
local dialogueUI: any = nil
local dialogueConfig: {[string]: any} = {}
local activeSession: any = nil

local function safeCallback(callback: any, label: string, ...: any)
    if type(callback) ~= "function" then
        return
    end

    local args = table.pack(...)
    local ok, err = pcall(function()
        callback(table.unpack(args, 1, args.n))
    end)

    if not ok then
        warn(("[DUSKY][DIALOGUE] %s callback failed: %s"):format(label, tostring(err)))
    end
end

function SessionMethods:GetStatus(): string
    return self.Status
end

function SessionMethods:Wait(): string
    while self.Status == "Playing" do
        task.wait()
    end
    return self.Status
end

function SessionMethods:_finish(reason: string)
    if self.Status ~= "Playing" then
        return
    end

    self.Reason = reason
    if reason == "Completed" then
        self.Status = "Completed"
    elseif reason == "Failed" then
        self.Status = "Failed"
    else
        self.Status = "Stopped"
    end

    if self.UI then
        self.UI:Destroy()
        self.UI = nil
    end

    if activeSession == self then
        activeSession = nil
    end

    safeCallback(self.Options.OnEnd, "OnEnd", reason, self)
end

function SessionMethods:Stop(reason: string?): boolean
    if self.Status ~= "Playing" then
        return false
    end

    self:_finish(reason or "Stopped")
    return true
end

function SessionMethods:_showNode(nodeId: string)
    if self.Status ~= "Playing" then
        return
    end

    local node = self.Definition.Nodes[nodeId]
    if type(node) ~= "table" then
        warn(("[DUSKY][DIALOGUE] Node '%s' does not exist."):format(nodeId))
        self:_finish("Failed")
        return
    end

    if type(node.Text) ~= "string" then
        warn(("[DUSKY][DIALOGUE] Node '%s' must define Text as a string."):format(nodeId))
        self:_finish("Failed")
        return
    end

    if node.Speaker ~= nil and type(node.Speaker) ~= "string" then
        warn(("[DUSKY][DIALOGUE] Node '%s' has an invalid Speaker value."):format(nodeId))
        self:_finish("Failed")
        return
    end

    if node.Portrait ~= nil and type(node.Portrait) ~= "string" then
        warn(("[DUSKY][DIALOGUE] Node '%s' has an invalid Portrait value."):format(nodeId))
        self:_finish("Failed")
        return
    end

    if node.Next ~= nil and type(node.Next) ~= "string" then
        warn(("[DUSKY][DIALOGUE] Node '%s' has an invalid Next value."):format(nodeId))
        self:_finish("Failed")
        return
    end

    local choices = node.Choices or {}
    if type(choices) ~= "table" then
        warn(("[DUSKY][DIALOGUE] Node '%s' Choices must be an array."):format(nodeId))
        self:_finish("Failed")
        return
    end

    for index, choice in ipairs(choices) do
        if type(choice) ~= "table" or type(choice.Text) ~= "string" or type(choice.Next) ~= "string" then
            warn(("[DUSKY][DIALOGUE] Choice %d in node '%s' must define Text and Next strings."):format(index, nodeId))
            self:_finish("Failed")
            return
        end
    end

    if #choices > 0 and node.Next ~= nil then
        warn(("[DUSKY][DIALOGUE] Node '%s' cannot define both Next and Choices."):format(nodeId))
        self:_finish("Failed")
        return
    end

    self.CurrentNode = nodeId
    safeCallback(self.Options.OnNodeChanged, "OnNodeChanged", nodeId, node)

    local displayNode = table.clone(node)
    if displayNode.CharacterDelay == nil then
        displayNode.CharacterDelay = dialogueConfig.DefaultCharacterDelay or 0.025
    end

    self.UI:ShowNode(
        displayNode,
        function()
            if self.Status ~= "Playing" then
                return
            end

            if node.Next then
                self:_showNode(node.Next)
            else
                self:_finish("Completed")
            end
        end,
        function(choice)
            if self.Status ~= "Playing" then
                return
            end
            self:_showNode(choice.Next)
        end
    )
end

function Dialogue.Play(definition: DialogueDefinition, options: PlayOptions?): Session
    if not initialized then
        error("DUSKY Dialogue is not initialized yet. Make sure the DUSKY client bootstrap has started.", 2)
    end
    if not enabled then
        error("DUSKY Dialogue is disabled in DuskyConfig.", 2)
    end
    if type(definition) ~= "table" or type(definition.Nodes) ~= "table" then
        error("Dialogue.Play expects a definition with a Nodes table.", 2)
    end

    local startNode = definition.StartNode or "Start"
    if type(startNode) ~= "string" or type(definition.Nodes[startNode]) ~= "table" then
        error("Dialogue definition must contain a valid StartNode (default: 'Start').", 2)
    end

    local settings = options or {}
    if settings.OnEnd ~= nil and type(settings.OnEnd) ~= "function" then
        error("OnEnd must be a function when provided.", 2)
    end
    if settings.OnNodeChanged ~= nil and type(settings.OnNodeChanged) ~= "function" then
        error("OnNodeChanged must be a function when provided.", 2)
    end

    if activeSession then
        activeSession:Stop("Replaced")
    end

    local currentPlayerGui = playerGui
    if not currentPlayerGui or not currentPlayerGui.Parent then
        error("PlayerGui is unavailable. Try starting the conversation after the player has loaded.", 2)
    end

    local ui = dialogueUI.Create(currentPlayerGui, textEngine, dialogueConfig)
    local session = setmetatable({
        Status = "Playing",
        Reason = nil,
        CurrentNode = nil,
        Definition = definition,
        Options = settings,
        UI = ui,
    }, SessionMethods)

    activeSession = session
    session:_showNode(startNode)
    return session
end

function Dialogue.Stop(reason: string?): boolean
    if not activeSession then
        return false
    end
    return activeSession:Stop(reason or "Stopped")
end

function Dialogue.IsPlaying(): boolean
    return activeSession ~= nil and activeSession.Status == "Playing"
end

function Dialogue.GetActiveSession(): Session?
    return activeSession
end

function Dialogue.Start(context: any)
    if initialized then
        context:Log("Dialogue was already initialized.")
        return
    end

    local Players = game:GetService("Players")
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local localPlayer = Players.LocalPlayer
    if not localPlayer then
        error("Dialogue must be started from a LocalScript on the client.")
    end

    local duskyFolder = ReplicatedStorage:WaitForChild("Dusky")
    local shared = duskyFolder:WaitForChild("Shared")
    local clientModules = duskyFolder:WaitForChild("ClientModules")
    local frameworkConfig = require(shared:WaitForChild("DuskyConfig"))

    dialogueConfig = frameworkConfig.Dialogue or {}
    enabled = dialogueConfig.Enabled ~= false

    textEngine = require(clientModules:WaitForChild("DuskyTextEngine"))
    dialogueUI = require(clientModules:WaitForChild("DuskyDialogueUI"))
    playerGui = localPlayer:WaitForChild("PlayerGui", 10) :: PlayerGui?

    if not playerGui then
        error("PlayerGui did not become available; Dialogue could not initialize.")
    end

    initialized = true
    context:Log("Dialogue core and runtime UI initialized.")
end

return Dialogue
