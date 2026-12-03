--- A tiny class system, because Lua ships with batteries removed.
--
--   local Animal = class("Animal")
--   function Animal:__construct(name) self.name = name end
--   local Dog = class("Dog", Animal)
--   local rex = Dog.new("Rex")      -- or Dog("Rex")

local function instanceOf(self, klass)
    local c = self.class or self
    while c do
        if c == klass then return true end
        c = c.super
    end
    return false
end

local function class(name, parent)
    local cls = {}
    cls.__index = cls
    cls.__name = name
    cls.class = cls
    cls.super = parent

    if parent then
        -- Metamethods are not inherited through __index, so copy them.
        for k, v in pairs(parent) do
            if type(k) == "string" and k:sub(1, 2) == "__"
                and k ~= "__index" and k ~= "__name" and k ~= "__construct" then
                cls[k] = v
            end
        end
    end

    function cls.new(...)
        local instance = setmetatable({}, cls)
        if cls.__construct then instance:__construct(...) end
        return instance
    end

    function cls.extend(childName)
        return class(childName, cls)
    end

    cls.instanceOf = instanceOf

    return setmetatable(cls, {
        __index = parent,
        __call = function(_, ...) return cls.new(...) end,
        __tostring = function() return "class " .. name end,
    })
end

return class
