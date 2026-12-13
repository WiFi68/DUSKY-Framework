--!strict
-- DUSKY CLIENT BOOTSTRAP
-- Add client ModuleScripts to ReplicatedStorage/Dusky/ClientModules and list them below.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DuskyFolder = ReplicatedStorage:WaitForChild("Dusky")
local Shared = DuskyFolder:WaitForChild("Shared")
local ClientModules = DuskyFolder:WaitForChild("ClientModules")

local Config = require(Shared:WaitForChild("DuskyConfig"))
local Core = require(Shared:WaitForChild("DuskyCore"))
local Diagnostics = Core.new("CLIENT", Config)

if Config.Diagnostics.PrintBanner then
    -- The banner itself is the brand mark; the startup result is logged below.
    print(Config.Branding.Banner)
    print("")
end

Diagnostics:Log("Client bootstrap online. Initializing modules...")
Diagnostics:AttachRuntimeMonitor()

local manifest = {
    {
        Name = "Text Engine",
        ScriptName = "DuskyTextEngine",
        ConfigKey = "TextEngine",
        Dependencies = {},
    },

    {
        Name = "Dialogue",
        ScriptName = "DuskyDialogue",
        ConfigKey = "Dialogue",
        Dependencies = {},
    },

    {
        Name = "Notifications",
        ScriptName = "DuskyNotifications",
        ConfigKey = "Notifications",
        Dependencies = {},
    },

    {
        Name = "Overhead Identity",
        ScriptName = "OverheadIdentityClient",
        ConfigKey = "OverheadIdentity",
        Dependencies = { "ModernBubbleChatConfig" },
    },
    {
        Name = "Dynamic Footsteps",
        ScriptName = "DuskyFootsteps",
        ConfigKey = "Footsteps",
        Dependencies = {},
    },
}

for _, entry in ipairs(manifest) do
    local moduleScript = ClientModules:FindFirstChild(entry.ScriptName)
    local enabled = Config.Modules[entry.ConfigKey] ~= false
    Diagnostics:StartModule(
        entry.Name,
        moduleScript,
        enabled,
        ReplicatedStorage,
        entry.Dependencies
    )
end

Diagnostics:Finish()

-- Expose a small, read-only-friendly status summary in Explorer.
local report = Diagnostics:GetReport()
DuskyFolder:SetAttribute("ClientStatus", if report.Failed == 0 then "Started" else "StartedWithIssues")
DuskyFolder:SetAttribute("ClientModulesStarted", report.Started)
DuskyFolder:SetAttribute("ClientModulesFailed", report.Failed)
DuskyFolder:SetAttribute("ClientRuntimeErrors", report.RuntimeErrors)
