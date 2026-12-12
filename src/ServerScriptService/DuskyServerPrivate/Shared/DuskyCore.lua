--!strict
-- DUSKY diagnostics, module lifecycle and runtime error monitor.

local Core = {}
Core.__index = Core

local function firstLine(message: string): string
    local line = string.match(message, "([^\r\n]+)") or message
    if #line > 240 then
        line = string.sub(line, 1, 237) .. "..."
    end
    return line
end

local function tracebackHandler(err: any): string
    return debug.traceback(tostring(err), 2)
end

function Core.new(side: string, config: any)
    local self = setmetatable({}, Core)
    self.Side = string.upper(side)
    self.Config = config or {}
    self.Records = {}
    self.RuntimeErrorCount = 0
    self.StartedCount = 0
    self.DisabledCount = 0
    self.FailedCount = 0
    self._connections = {}
    self._reportedRuntimeKeys = {}
    self._activeModule = "Bootstrap"
    return self
end

function Core:_write(level: string, message: string)
    if self.Config.Diagnostics and self.Config.Diagnostics.Enabled == false then
        return
    end
    local line = ("[DUSKY][%s][%s] %s"):format(self.Side, string.upper(level), message)
    if level == "WARN" or level == "ERROR" or level == "FAILED" then
        warn(line)
    else
        print(line)
    end
end

function Core:Log(message: string)
    self:_write("INFO", message)
end

function Core:Warn(message: string)
    self:_write("WARN", message)
end

function Core:Error(message: string)
    self:_write("ERROR", message)
end

function Core:ReportRuntimeError(sourceName: string, message: string, stackTrace: string?)
    self.RuntimeErrorCount += 1
    self:_write("ERROR", ("Runtime error in %s: %s"):format(sourceName, firstLine(message)))

    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local duskyFolder = ReplicatedStorage:FindFirstChild("Dusky")
    if duskyFolder then
        local attributeName = if self.Side == "CLIENT" then "ClientRuntimeErrors" else "ServerRuntimeErrors"
        duskyFolder:SetAttribute(attributeName, self.RuntimeErrorCount)
    end

    local diagnostics = self.Config.Diagnostics or {}
    if (diagnostics.ShowTracebacks or self.Config.DebugMode == true) and stackTrace then
        print(("[DUSKY][%s][TRACEBACK][%s]\n%s"):format(self.Side, sourceName, stackTrace))
    end
end

function Core:AttachRuntimeMonitor()
    local diagnostics = self.Config.Diagnostics or {}
    if diagnostics.CaptureRuntimeErrors == false then
        self:Log("Runtime error monitoring disabled by configuration.")
        return
    end

    if self.Side == "CLIENT" then
        local ok, connectionOrError = pcall(function()
            local LogService = game:GetService("LogService")
            return LogService.MessageOut:Connect(function(message: string, messageType: Enum.MessageType)
                if messageType ~= Enum.MessageType.MessageError then
                    return
                end
                if string.sub(message, 1, 7) == "[DUSKY]" then
                    return
                end
                self:ReportRuntimeError("Client runtime", message, nil)
            end)
        end)
        if ok and connectionOrError then
            table.insert(self._connections, connectionOrError)
        else
            self:Warn("Could not attach client runtime error monitor: " .. tostring(connectionOrError))
        end
    else
        local ok, connectionOrError = pcall(function()
            local ScriptContext = game:GetService("ScriptContext")
            return ScriptContext.Error:Connect(function(message: string, stackTrace: string, sourceScript: Instance)
                local sourceName = "Unknown script"
                if sourceScript then
                    sourceName = sourceScript:GetFullName()
                end
                self:ReportRuntimeError(sourceName, message, stackTrace)
            end)
        end)
        if ok and connectionOrError then
            table.insert(self._connections, connectionOrError)
        else
            self:Warn("Could not attach server runtime error monitor: " .. tostring(connectionOrError))
        end
    end
end

function Core:_makeModuleContext(moduleName: string)
    local core = self
    local context = {
        Side = self.Side,
        ModuleName = moduleName,
    }

    function context:Log(message: string)
        core:_write("INFO", ("[%s] %s"):format(moduleName, message))
    end

    function context:Warn(message: string)
        core:_write("WARN", ("[%s] %s"):format(moduleName, message))
    end

    function context:Error(message: string)
        core:ReportRuntimeError(moduleName, message, nil)
    end

    function context:Protect(label: string, callback: (...any) -> ...any, ...: any)
        local args = table.pack(...)
        local results = table.pack(xpcall(function()
            return callback(table.unpack(args, 1, args.n))
        end, tracebackHandler))
        if not results[1] then
            core:ReportRuntimeError(moduleName .. "/" .. label, tostring(results[2]), tostring(results[2]))
        end
        return table.unpack(results, 1, results.n)
    end

    function context:Connect(signal: RBXScriptSignal, label: string, callback: (...any) -> ())
        return signal:Connect(function(...)
            local args = table.pack(...)
            local ok, err = xpcall(function()
                callback(table.unpack(args, 1, args.n))
            end, tracebackHandler)
            if not ok then
                core:ReportRuntimeError(moduleName .. "/" .. label, tostring(err), tostring(err))
            end
        end)
    end

    function context:Spawn(label: string, callback: () -> ())
        return task.spawn(function()
            local ok, err = xpcall(callback, tracebackHandler)
            if not ok then
                core:ReportRuntimeError(moduleName .. "/" .. label, tostring(err), tostring(err))
            end
        end)
    end

    return context
end

function Core:StartModule(
    moduleName: string,
    moduleScript: Instance?,
    enabled: boolean,
    dependencyRoot: Instance?,
    dependencyNames: {string}?
)
    local startedAt = os.clock()
    local record = {
        Name = moduleName,
        Status = "STARTING",
        Duration = 0,
        Error = nil,
    }
    table.insert(self.Records, record)

    if not enabled then
        record.Status = "DISABLED"
        self.DisabledCount += 1
        self:_write("STATUS", moduleName .. string.rep(".", math.max(2, 30 - #moduleName)) .. " DISABLED")
        return false
    end

    if dependencyNames and #dependencyNames > 0 then
        for _, dependencyName in ipairs(dependencyNames) do
            if not dependencyRoot or not dependencyRoot:FindFirstChild(dependencyName) then
                record.Status = "FAILED"
                record.Error = "Missing dependency: " .. dependencyName
                record.Duration = os.clock() - startedAt
                self.FailedCount += 1
                self:_write("FAILED", moduleName .. " could not start; missing dependency " .. dependencyName)
                return false
            end
        end
    end

    if not moduleScript or not moduleScript:IsA("ModuleScript") then
        record.Status = "FAILED"
        record.Error = "ModuleScript not found"
        record.Duration = os.clock() - startedAt
        self.FailedCount += 1
        self:_write("FAILED", moduleName .. " ModuleScript was not found")
        return false
    end

    self._activeModule = moduleName
    local typedModuleScript = moduleScript :: ModuleScript
    local requireOk, moduleOrError = xpcall(function()
        return require(typedModuleScript)
    end, tracebackHandler)

    if not requireOk then
        record.Status = "FAILED"
        record.Error = tostring(moduleOrError)
        record.Duration = os.clock() - startedAt
        self.FailedCount += 1
        self:_write("FAILED", moduleName .. " failed while requiring: " .. firstLine(tostring(moduleOrError)))
        local diagnostics = self.Config.Diagnostics or {}
        if diagnostics.ShowTracebacks then
            print(("[DUSKY][%s][TRACEBACK][%s]\n%s"):format(self.Side, moduleName, tostring(moduleOrError)))
        end
        return false
    end

    if type(moduleOrError) ~= "table" or type(moduleOrError.Start) ~= "function" then
        record.Status = "FAILED"
        record.Error = "Module must return a table with a Start(context) function"
        record.Duration = os.clock() - startedAt
        self.FailedCount += 1
        self:_write("FAILED", moduleName .. " must return { Start = function(context) ... end }")
        return false
    end

    local startOk, startResult = xpcall(function()
        return moduleOrError.Start(self:_makeModuleContext(moduleName))
    end, tracebackHandler)

    record.Duration = os.clock() - startedAt
    if not startOk then
        record.Status = "FAILED"
        record.Error = tostring(startResult)
        self.FailedCount += 1
        self:_write("FAILED", moduleName .. " failed during startup: " .. firstLine(tostring(startResult)))
        local diagnostics = self.Config.Diagnostics or {}
        if diagnostics.ShowTracebacks then
            print(("[DUSKY][%s][TRACEBACK][%s]\n%s"):format(self.Side, moduleName, tostring(startResult)))
        end
        return false
    end

    record.Status = "STARTED"
    self.StartedCount += 1
    self:_write("STATUS", ("%s%s STARTED  (%.1f ms)"):format(
        moduleName,
        string.rep(".", math.max(2, 30 - #moduleName)),
        record.Duration * 1000
    ))
    return true
end

function Core:Finish()
    local total = #self.Records
    self:Log(("Modules: %d started | %d disabled | %d failed"):format(
        self.StartedCount,
        self.DisabledCount,
        self.FailedCount
    ))

    if self.FailedCount == 0 then
        self:Log(("DUSKY %s STARTED!"):format(self.Side))
    else
        self:Warn(("DUSKY %s STARTED WITH ISSUES (%d/%d modules failed)"):format(
            self.Side,
            self.FailedCount,
            total
        ))
    end
end

function Core:GetReport()
    local copy = {}
    for index, record in ipairs(self.Records) do
        copy[index] = table.clone(record)
    end
    return {
        Side = self.Side,
        Version = self.Config.Version or "unknown",
        Started = self.StartedCount,
        Disabled = self.DisabledCount,
        Failed = self.FailedCount,
        RuntimeErrors = self.RuntimeErrorCount,
        Modules = copy,
    }
end

return Core
