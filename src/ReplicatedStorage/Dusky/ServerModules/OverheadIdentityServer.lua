-- DUSKY SERVER MODULE PROXY
-- The implementation is stored in ServerScriptService.

local target = game:GetService("ServerScriptService"):WaitForChild("DuskyServerPrivate"):WaitForChild("ServerModules"):WaitForChild("OverheadIdentityServer")
return require(target)
