--- Illuminate\Support\Facades\*
--
-- PHP: Route::get('/', ...)        Lua: Route.get("/", ...)
--
-- A facade is a table whose every field is a function forwarding to the
-- instance resolved from the container. Static proxies to dynamic objects
-- pretending to be static classes. The dream lives on.

local Container = require("Illuminate.Container.Container")

local Facades = {}
local fakes = {}

local function facade(accessor)
    return setmetatable({}, {
        __index = function(_, method)
            if method == "getFacadeRoot" then
                return function() return fakes[accessor] or Container.getInstance():make(accessor) end
            end
            if method == "swap" then
                return function(instance) fakes[accessor] = instance end
            end
            if method == "clearResolvedInstance" then
                return function() fakes[accessor] = nil end
            end
            return function(...)
                local root = fakes[accessor] or Container.getInstance():make(accessor)
                local target = root[method]
                if type(target) ~= "function" then
                    error(("Call to undefined method [%s] on facade [%s]."):format(tostring(method), accessor), 2)
                end
                return target(root, ...)
            end
        end,
        __newindex = function() error("Facades are read-only.", 2) end,
    })
end

Facades.make = facade

local accessors = {
    App = "app", Artisan = "artisan", Cache = "cache", Config = "config", DB = "db",
    Event = "events", Log = "log", Route = "router", Schema = "schema", URL = "url",
    View = "view", Ai = "ai", Request = "request",
}

for name, accessor in pairs(accessors) do Facades[name] = facade(accessor) end

--- Validator.make(data, rules) has no instance to resolve; it is just static.
Facades.Validator = require("Illuminate.Validation.Validator")

--- Blade.render("Hello {{ name }}", { name = "World" }) / Blade.directive(...)
Facades.Blade = {
    render = function(template, data)
        return Container.getInstance():make("view"):renderString(template, data)
    end,
    directive = function(name, handler)
        require("Illuminate.View.BladeCompiler").directive(name, handler)
    end,
    compileString = function(template)
        return require("Illuminate.View.BladeCompiler").new():compileString(template)
    end,
}

--- The Derek facade. Every method resolves to the same thing.
Facades.Derek = setmetatable({}, {
    __index = function()
        return function() error("We don't talk about Derek.", 2) end
    end,
    __newindex = function() error("We don't talk about Derek.", 2) end,
    __call = function() error("We don't talk about Derek.", 2) end,
})

return Facades
