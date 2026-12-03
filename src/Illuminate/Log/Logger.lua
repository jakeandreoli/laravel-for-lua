--- Illuminate\Log\Logger: writes storage/logs/laravel.log, which you will
--- never read until production is on fire.

local class = require("Illuminate.Support.class")
local Json = require("Illuminate.Support.Json")

local Logger = class("Logger")

local levels = { "emergency", "alert", "critical", "error", "warning", "notice", "info", "debug" }

function Logger:__construct(path, environment)
    self.path = path
    self.environment = environment or "local"
    self.records = {}
    self.listeners = {}
end

function Logger:listen(callback) self.listeners[#self.listeners + 1] = callback end

function Logger:log(level, message, context)
    local line = ("[%s] %s.%s: %s"):format(os.date("!%Y-%m-%d %H:%M:%S"), self.environment,
        level:upper(), tostring(message))
    if context and next(context) ~= nil then line = line .. " " .. Json.encode(context) end

    self.records[#self.records + 1] = { level = level, message = tostring(message), context = context or {} }
    for _, listener in ipairs(self.listeners) do listener(level, message, context or {}) end

    if self.path then
        local file = io.open(self.path, "a")
        if file then
            file:write(line, "\n")
            file:close()
        end
    end
    return line
end

for _, level in ipairs(levels) do
    Logger[level] = function(self, message, context) return self:log(level, message, context) end
end

return Logger
