--- Illuminate\Container\Container
--
-- Lua has no reflection, so there is no autowiring by type-hint. Instead a
-- class may declare `Class.inject = { "abstract", ... }` and the container
-- will resolve those and pass them to the constructor.

local class = require("Illuminate.Support.class")

local Container = class("Container")

local instance

function Container:__construct()
    self.bindings = {}
    self.instances = {}
    self.aliases = {}
    self.resolvingCallbacks = {}
    self.extenders = {}
    self.buildStack = {}
end

function Container.getInstance()
    if not instance then instance = Container.new() end
    return instance
end

function Container.setInstance(container)
    instance = container
    return container
end

function Container:getAlias(abstract)
    local seen = {}
    while self.aliases[abstract] do
        if seen[abstract] then error("[" .. tostring(abstract) .. "] is aliased to itself.") end
        seen[abstract] = true
        abstract = self.aliases[abstract]
    end
    return abstract
end

function Container:alias(abstract, alias)
    if abstract == alias then error("[" .. tostring(abstract) .. "] is aliased to itself.") end
    self.aliases[alias] = abstract
end

function Container:bind(abstract, concrete, shared)
    self.instances[abstract] = nil
    self.aliases[abstract] = nil
    self.bindings[abstract] = { concrete = concrete or abstract, shared = shared or false }
    return self
end

function Container:bindIf(abstract, concrete, shared)
    if not self:bound(abstract) then self:bind(abstract, concrete, shared) end
    return self
end

function Container:singleton(abstract, concrete)
    return self:bind(abstract, concrete, true)
end

function Container:scoped(abstract, concrete)
    return self:singleton(abstract, concrete)
end

function Container:instance(abstract, object)
    self.aliases[abstract] = nil
    self.instances[abstract] = object
    return object
end

function Container:bound(abstract)
    return self.bindings[abstract] ~= nil
        or self.instances[abstract] ~= nil
        or self.aliases[abstract] ~= nil
end

Container.has = Container.bound

function Container:resolved(abstract)
    return self.instances[self:getAlias(abstract)] ~= nil
end

function Container:extend(abstract, closure)
    abstract = self:getAlias(abstract)
    if self.instances[abstract] ~= nil then
        self.instances[abstract] = closure(self.instances[abstract], self)
    else
        self.extenders[abstract] = self.extenders[abstract] or {}
        table.insert(self.extenders[abstract], closure)
    end
end

function Container:resolving(abstract, callback)
    abstract = self:getAlias(abstract)
    self.resolvingCallbacks[abstract] = self.resolvingCallbacks[abstract] or {}
    table.insert(self.resolvingCallbacks[abstract], callback)
end

function Container:build(concrete, parameters)
    parameters = parameters or {}
    if type(concrete) == "function" then
        return concrete(self, parameters)
    end
    if type(concrete) == "string" then
        local ok, module = pcall(require, concrete)
        if not ok or type(module) ~= "table" then
            error(("Target class [%s] does not exist."):format(concrete), 0)
        end
        concrete = module
    end
    if type(concrete) == "table" and type(concrete.new) == "function" then
        local args = {}
        for i, dependency in ipairs(concrete.inject or {}) do
            args[i] = self:make(dependency)
        end
        for _, parameter in ipairs(parameters) do args[#args + 1] = parameter end
        return concrete.new(table.unpack(args))
    end
    return concrete
end

function Container:make(abstract, parameters)
    abstract = self:getAlias(abstract)

    if self.instances[abstract] ~= nil and not parameters then
        return self.instances[abstract]
    end

    for _, building in ipairs(self.buildStack) do
        if building == abstract then
            error(("Circular dependency detected while resolving [%s]."):format(tostring(abstract)), 0)
        end
    end

    local binding = self.bindings[abstract]
    local concrete = binding and binding.concrete or abstract

    table.insert(self.buildStack, abstract)
    local ok, object = pcall(self.build, self, concrete, parameters)
    table.remove(self.buildStack)
    if not ok then error(object, 0) end

    for _, extender in ipairs(self.extenders[abstract] or {}) do
        object = extender(object, self)
    end

    if binding and binding.shared and not parameters then
        self.instances[abstract] = object
    end

    for _, callback in ipairs(self.resolvingCallbacks[abstract] or {}) do
        callback(object, self)
    end

    return object
end

function Container:makeWith(abstract, parameters) return self:make(abstract, parameters) end
function Container:get(abstract) return self:make(abstract) end

--- Call "Module@method" strings, { object, "method" } pairs, or functions.
function Container:call(callback, parameters)
    parameters = parameters or {}
    if type(callback) == "string" then
        local target, method = callback:match("^(.-)@(.+)$")
        callback = { self:make(target or callback), method or "__invoke" }
    end
    if type(callback) == "table" and callback[2] then
        local object, method = callback[1], callback[2]
        if type(object) == "string" then object = self:make(object) end
        return object[method](object, table.unpack(parameters))
    end
    return callback(table.unpack(parameters))
end

function Container:forgetInstance(abstract) self.instances[abstract] = nil end

function Container:flush()
    self.bindings, self.instances, self.aliases = {}, {}, {}
    self.resolvingCallbacks, self.extenders = {}, {}
end

return Container
