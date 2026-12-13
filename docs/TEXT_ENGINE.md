# DUSKY Text Engine

The DUSKY Text Engine is a client-side utility module for revealing and setting text on existing Roblox GUI text objects. It deliberately does not create a dialogue box or manage dialogue state; those responsibilities belong to the future Dialogue module.

## Installation

The module is installed at:

\`ReplicatedStorage/Dusky/ClientModules/DuskyTextEngine\`

The client bootstrap starts it automatically when \`DuskyConfig.Modules.TextEngine\` is enabled.

## Basic usage

~~~lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Dusky = ReplicatedStorage:WaitForChild("Dusky")
local ClientModules = Dusky:WaitForChild("ClientModules")

local TextEngine = require(ClientModules:WaitForChild("DuskyTextEngine"))
local label = script.Parent:WaitForChild("DialogueText")

local playback = TextEngine.Typewrite(label, "Hello! Welcome to DUSKY.")

local result = playback:Wait()
print("Text playback:", result)
~~~

## Public API

### \`TextEngine.SetText(target, text)\`

Sets text immediately and removes any active grapheme limit.

### \`TextEngine.Typewrite(target, text, options?)\`

Starts a typewriter playback and returns a playback handle. Supported targets are \`TextLabel\`, \`TextButton\`, and \`TextBox\`.

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| \`CharacterDelay\` | number | \`DuskyConfig.TextEngine.DefaultCharacterDelay\` | Delay between visible graphemes, in seconds. Zero reveals the text immediately. |
| \`StartDelay\` | number | \`0\` | Delay before the first grapheme is revealed. |
| \`OnComplete\` | function | \`nil\` | Callback invoked after successful completion. It is not invoked when playback is cancelled or fails. |

Example:

~~~lua
local playback = TextEngine.Typewrite(label, "This line is a little slower.", {
    CharacterDelay = 0.045,
    StartDelay = 0.25,
    OnComplete = function()
        print("Line finished.")
    end,
})
~~~

### Playback handle

- \`playback.Status\`: \`Playing\`, \`Completed\`, \`Cancelled\`, or \`Failed\`.
- \`playback:Cancel(revealText?)\`: cancels playback. Text is fully revealed by default; pass \`false\` to preserve the current visible amount.
- \`playback:Wait()\`: yields until playback is no longer running, then returns its status.

Starting another typewriter on the same target cancels the previous playback automatically.

### \`TextEngine.Cancel(target, revealText?)\`

Cancels the target's active playback. Returns \`false\` when no playback is active. Text is fully revealed by default; pass \`false\` to preserve the current visible amount.

## Configuration

~~~lua
Modules = {
    TextEngine = true,
},

TextEngine = {
    DefaultCharacterDelay = 0.025,
},
~~~

The module uses Roblox's \`ContentText\` and \`MaxVisibleGraphemes\` properties and Luau's \`utf8.graphemes()\` iterator. This keeps playback aligned with displayed grapheme clusters and avoids splitting combined Unicode characters. RichText markup is handled by the target GUI object.

## Current scope

This is the initial engine foundation. It provides immediate text assignment, cancellable typewriter playback, completion callbacks, and playback status. It does not yet include dialogue sequencing, branching, choice prompts, sound effects, automatic UI creation, or localization management. Those belong to later work and the Dialogue module.
