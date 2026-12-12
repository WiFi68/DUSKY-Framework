-- DUSKY SERVER MODULE PROXY
-- The implementation is stored in ServerScriptService.

local ServerScriptService = game:GetService("ServerScriptService")
local privateRoot = ServerScriptService:WaitForChild("DuskyServerPrivate")
local privateModules = privateRoot:WaitForChild("ServerModules")

local target = privateModules:WaitForChild("OverheadIdentityServer")
return require(target)
