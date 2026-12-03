--- Illuminate\Events\Dispatcher

local class = require("Illuminate.Support.class")
local Str = require("Illuminate.Support.Str")

local Dispatcher = class("EventDispatcher")

function Dispatcher:__construct(container)
    self.container = container
    self.listeners = {}
    self.wildcards = {}
end

function Dispatcher:listen(events, listener)
    if type(events) ~= "table" then events = { events } end
    for _, event in ipairs(events) do
        local bucket = event:find("*", 1, true) and self.wildcards or self.listeners
        bucket[event] = bucket[event] or {}
        table.insert(bucket[event], listener)
    end
end

function Dispatcher:hasListeners(event)
    if self.listeners[event] and #self.listeners[event] > 0 then return true end
    for pattern in pairs(self.wildcards) do
        if Str.is(pattern, event) then return true end
    end
    return false
end

function Dispatcher:getListeners(event)
    local out = {}
    for _, listener in ipairs(self.listeners[event] or {}) do out[#out + 1] = listener end
    for pattern, listeners in pairs(self.wildcards) do
        if Str.is(pattern, event) then
            for _, listener in ipairs(listeners) do
                out[#out + 1] = function(...) return listener(event, ...) end
            end
        end
    end
    return out
end

local function invoke(self, listener, ...)
    if type(listener) == "function" then return listener(...) end
    if type(listener) == "string" and self.container then
        local target, method = listener:match("^(.-)@(.+)$")
        local object = self.container:make(target or listener)
        return object[method or "handle"](object, ...)
    end
    if type(listener) == "table" then
        return listener.handle(listener, ...)
    end
end

--- Dispatch an event. Events may be strings or objects carrying a `name`
--- (or class `__name`). Returning false from a listener halts propagation.
function Dispatcher:dispatch(event, payload, halt)
    local name = event
    local args
    if type(event) == "table" then
        name = event.name or event.__name
        args = { event }
    elseif type(payload) == "table" and not payload.class then
        args = payload
    else
        args = { payload }
    end

    local responses = {}
    for _, listener in ipairs(self:getListeners(name)) do
        local response = invoke(self, listener, table.unpack(args))
        if halt and response ~= nil then return response end
        if response == false then break end
        responses[#responses + 1] = response
    end
    if halt then return nil end
    return responses
end

function Dispatcher:until_(event, payload) return self:dispatch(event, payload, true) end

function Dispatcher:forget(event)
    self.listeners[event] = nil
    self.wildcards[event] = nil
end

return Dispatcher
