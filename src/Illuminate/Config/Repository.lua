--- Illuminate\Config\Repository

local class = require("Illuminate.Support.class")
local Arr = require("Illuminate.Support.Arr")

local Repository = class("ConfigRepository")

function Repository:__construct(items)
    self.items = items or {}
end

function Repository:has(key) return Arr.has(self.items, key) end

function Repository:get(key, default)
    local value = Arr.get(self.items, key)
    if value == nil then
        if type(default) == "function" then return default() end
        return default
    end
    return value
end

function Repository:set(key, value)
    if type(key) == "table" then
        for k, v in pairs(key) do Arr.set(self.items, k, v) end
    else
        Arr.set(self.items, key, value)
    end
end

function Repository:push(key, value)
    local list = self:get(key, {})
    list[#list + 1] = value
    self:set(key, list)
end

function Repository:all() return self.items end

return Repository
