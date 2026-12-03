--- Illuminate\Pipeline\Pipeline
--
--   Pipeline.new(app):send(request):through(middleware):thenReturn()

local class = require("Illuminate.Support.class")

local Pipeline = class("Pipeline")

function Pipeline:__construct(container)
    self.container = container
    self.pipes = {}
    self.method = "handle"
end

function Pipeline:send(passable)
    self.passable = passable
    return self
end

function Pipeline:through(pipes)
    self.pipes = pipes or {}
    return self
end

function Pipeline:pipe(pipe)
    self.pipes[#self.pipes + 1] = pipe
    return self
end

function Pipeline:via(method)
    self.method = method
    return self
end

local function resolve(self, pipe)
    local parameters = {}
    if type(pipe) == "string" then
        local name, raw = pipe:match("^(.-):(.*)$")
        if name then
            pipe = name
            for parameter in raw:gmatch("[^,]+") do parameters[#parameters + 1] = parameter end
        end
        if not self.container then
            error("A container is required to resolve pipe [" .. pipe .. "].")
        end
        pipe = self.container:make(pipe)
    end
    return pipe, parameters
end

function Pipeline:then_(destination)
    local next = destination
    for i = #self.pipes, 1, -1 do
        local inner, definition = next, self.pipes[i]
        next = function(passable)
            local pipe, parameters = resolve(self, definition)
            if type(pipe) == "function" then
                return pipe(passable, inner, table.unpack(parameters))
            end
            return pipe[self.method](pipe, passable, inner, table.unpack(parameters))
        end
    end
    return next(self.passable)
end

function Pipeline:thenReturn()
    return self:then_(function(passable) return passable end)
end

return Pipeline
