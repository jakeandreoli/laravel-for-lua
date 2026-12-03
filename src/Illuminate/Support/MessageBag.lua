--- Illuminate\Support\MessageBag

local class = require("Illuminate.Support.class")

local MessageBag = class("MessageBag")

function MessageBag:__construct(messages)
    self.messages = {}
    self.order = {}
    for key, list in pairs(messages or {}) do
        for _, message in ipairs(type(list) == "table" and list or { list }) do
            self:add(key, message)
        end
    end
end

function MessageBag:add(key, message)
    if not self.messages[key] then
        self.messages[key] = {}
        self.order[#self.order + 1] = key
    end
    table.insert(self.messages[key], message)
    return self
end

function MessageBag:has(key) return self.messages[key] ~= nil end
function MessageBag:get(key) return self.messages[key] or {} end

function MessageBag:first(key)
    if key then return (self.messages[key] or {})[1] end
    local firstKey = self.order[1]
    return firstKey and self.messages[firstKey][1] or nil
end

function MessageBag:all()
    local out = {}
    for _, key in ipairs(self.order) do
        for _, message in ipairs(self.messages[key]) do out[#out + 1] = message end
    end
    return out
end

function MessageBag:keys() return self.order end
function MessageBag:count() return #self:all() end
function MessageBag:any() return #self.order > 0 end
function MessageBag:isEmpty() return #self.order == 0 end
function MessageBag:isNotEmpty() return #self.order > 0 end
function MessageBag:toArray() return self.messages end

return MessageBag
