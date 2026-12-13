# DUSKY Dialogue

DUSKY Dialogue is an early client-side conversation system built on the standalone DUSKY Text Engine. It includes a conversation-flow core and a runtime-generated UI, so developers do not need to build a ScreenGui or provide UI assets.

## Installation

The two client modules live at:

- \`ReplicatedStorage/Dusky/ClientModules/DuskyDialogue\`
- \`ReplicatedStorage/Dusky/ClientModules/DuskyDialogueUI\`

The DUSKY client bootstrap starts the core module. The UI module is a helper required by the core and should not be added to the bootstrap manifest.

Enable \`DuskyConfig.Modules.Dialogue\` and keep \`DuskyConfig.Modules.TextEngine\` enabled.

## Quick start

Require Dialogue from a LocalScript after the DUSKY client bootstrap has completed:

~~~lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Dusky = ReplicatedStorage:WaitForChild("Dusky")

while Dusky:GetAttribute("ClientStatus") == nil do
    task.wait()
end

local ClientModules = Dusky:WaitForChild("ClientModules")
local Dialogue = require(ClientModules:WaitForChild("DuskyDialogue"))

local conversation = {
    StartNode = "greeting",

    Nodes = {
        greeting = {
            Speaker = "Guide",
            Text = "Hello! Welcome to this experience.",
            Portrait = "rbxassetid://123456789",
            Next = "question",
        },

        question = {
            Speaker = "Guide",
            Text = "Would you like to hear more?",
            Choices = {
                { Text = "Yes, tell me more.", Next = "more" },
                { Text = "Maybe another time.", Next = "goodbye" },
            },
        },

        more = {
            Speaker = "Guide",
            Text = "DUSKY Dialogue supports linked nodes and branching choices.",
            Next = "goodbye",
        },

        goodbye = {
            Speaker = "Guide",
            Text = "Thanks for stopping by!",
        },
    },
}

local session = Dialogue.Play(conversation, {
    OnEnd = function(reason)
        print("Dialogue ended:", reason)
    end,
})

print("Session status:", session:Wait())
~~~

The portrait is optional. Replace the example asset ID with an image your experience is allowed to use, or omit the \`Portrait\` field.

## Conversation format

A conversation definition contains a \`Nodes\` dictionary and an optional \`StartNode\`. When \`StartNode\` is omitted, Dialogue looks for a node named \`Start\`.

Each node supports:

| Field | Type | Required | Description |
| --- | --- | --- | --- |
| \`Speaker\` | string | No | Name displayed above the line. Defaults to \`Unknown\`. |
| \`Text\` | string | Yes | Dialogue text. RichText markup is supported. |
| \`Portrait\` | string | No | Image asset URI displayed beside the text. |
| \`CharacterDelay\` | number | No | Per-node typewriter delay in seconds. Defaults to the Dialogue configuration. |
| \`StartDelay\` | number | No | Delay before the typewriter begins. |
| \`Next\` | string | Conditional | Next node for a linear step. |
| \`Choices\` | array | Conditional | Choices shown after the line is revealed. Each choice requires \`Text\` and \`Next\`. |

A node must use either \`Next\` or \`Choices\`, not both. A node with neither ends the conversation when the player continues.

A choice is shaped like:

~~~lua
{
    Text = "Choice label shown to the player",
    Next = "node_id",
}
~~~

All node references are resolved when the player advances or selects a choice. A missing target ends the session with status \`Failed\` and reports a warning.

## Public API

### \`Dialogue.Play(definition, options?)\`

Creates the dialogue UI, starts at the configured starting node, and returns a session handle. Starting a new conversation replaces the current active conversation.

Options:

- \`OnEnd(reason, session)\`: called when the session ends. Reasons include \`Completed\`, \`Stopped\`, \`Replaced\`, and \`Failed\`.
- \`OnNodeChanged(nodeId, node)\`: called when a node becomes active.

### Session handle

- \`session.Status\`: \`Playing\`, \`Completed\`, \`Stopped\`, or \`Failed\`.
- \`session.CurrentNode\`: ID of the currently displayed node.
- \`session:Stop()\`: stops the conversation and removes its UI.
- \`session:Wait()\`: yields until the session ends, then returns its status.
- \`session:GetStatus()\`: returns the current status.

### Module helpers

- \`Dialogue.Stop(reason?)\`: stops the active conversation, if any.
- \`Dialogue.IsPlaying()\`: returns whether a conversation is active.
- \`Dialogue.GetActiveSession()\`: returns the active session or \`nil\`.

## Configuration

The shared \`DuskyConfig.lua\` includes:

~~~lua
Modules = {
    TextEngine = true,
    Dialogue = true,
},

Dialogue = {
    Enabled = true,
    DefaultCharacterDelay = 0.025,
    AllowSkip = true,
    DimBackground = true,
},
~~~

Individual nodes can override the default typewriter delay with \`CharacterDelay\`. Players can skip the typewriter reveal when \`AllowSkip\` is enabled. The UI creates its ScreenGui, panel, portrait, text labels, continue button, and choice buttons at runtime.

## Current scope and limitations

This is the first Dialogue core/UI implementation. It supports one active conversation per client, linear node progression, branching choices, optional portraits, a generated responsive panel, typewriter playback, callbacks, and session cancellation.

Dialogue content is local client-side data in this version. It does not implement server-authoritative dialogue decisions, NPC interaction prompts, voice acting, audio cues, localization tooling, persistence, or a visual dialogue editor. Roblox Studio runtime and multiplayer behavior still need validation before the system should be considered production-ready.
