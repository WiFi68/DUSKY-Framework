--!strict
-- DUSKY SERVER BOOTSTRAP
-- Add server ModuleScripts to ReplicatedStorage/Dusky/ServerModules and list them below.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DuskyFolder = ReplicatedStorage:WaitForChild("Dusky")
local Shared = DuskyFolder:WaitForChild("Shared")
local ServerModules = DuskyFolder:WaitForChild("ServerModules")

local Config = require(Shared:WaitForChild("DuskyConfig"))
local Core = require(Shared:WaitForChild("DuskyCore"))
local Diagnostics = Core.new("SERVER", Config)

if Config.Diagnostics.PrintBanner then
    -- The banner itself is the brand mark; the startup result is logged below.
    print(Config.Branding.Banner)
    print("")
end

Diagnostics:Log("Server bootstrap online. Initializing modules...")
Diagnostics:AttachRuntimeMonitor()

local manifest = {
    {
        Name = "Overhead Identity",
        ScriptName = "OverheadIdentityServer",
        ConfigKey = "OverheadIdentity",
        Dependencies = { "ModernBubbleChatConfig" },
    },
}

for _, entry in ipairs(manifest) do
    local moduleScript = ServerModules:FindFirstChild(entry.ScriptName)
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
local report = Diagnostics:GetReport()
DuskyFolder:SetAttribute("ServerStatus", if report.Failed == 0 then "Started" else "StartedWithIssues")
DuskyFolder:SetAttribute("ServerModulesStarted", report.Started)
DuskyFolder:SetAttribute("ServerModulesFailed", report.Failed)
DuskyFolder:SetAttribute("ServerRuntimeErrors", report.RuntimeErrors)
