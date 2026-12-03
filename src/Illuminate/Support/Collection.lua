--- Illuminate\Support\Collection: the reason people put up with PHP.

local class = require("Illuminate.Support.class")
local Arr = require("Illuminate.Support.Arr")

local Collection = class("Collection")

local function get(item, key)
    if type(key) == "function" then return key(item) end
    return Arr.get(item, key)
end

local operators = {
    ["="] = function(a, b) return a == b end,
    ["=="] = function(a, b) return a == b end,
    ["!="] = function(a, b) return a ~= b end,
    ["<>"] = function(a, b) return a ~= b end,
    ["<"] = function(a, b) return a < b end,
    [">"] = function(a, b) return a > b end,
    ["<="] = function(a, b) return a <= b end,
    [">="] = function(a, b) return a >= b end,
}

function Collection:__construct(items)
    if type(items) == "table" and items.class == Collection then items = items.items end
    self.items = items or {}
end

function Collection.make(items) return Collection.new(items) end

function Collection.times(n, callback)
    local items = {}
    for i = 1, n do items[i] = callback and callback(i) or i end
    return Collection.new(items)
end

function Collection:all() return self.items end
function Collection:count() return #self.items end
function Collection:isEmpty() return #self.items == 0 end
function Collection:isNotEmpty() return #self.items > 0 end
function Collection:__len() return #self.items end

function Collection:each(callback)
    for i, item in ipairs(self.items) do
        if callback(item, i) == false then break end
    end
    return self
end

function Collection:map(callback)
    local out = {}
    for i, item in ipairs(self.items) do out[i] = callback(item, i) end
    return Collection.new(out)
end

function Collection:filter(callback)
    local out = {}
    for i, item in ipairs(self.items) do
        local keep
        if callback then keep = callback(item, i) else keep = item end
        if keep then out[#out + 1] = item end
    end
    return Collection.new(out)
end

function Collection:reject(callback)
    return self:filter(function(item, i) return not callback(item, i) end)
end

function Collection:reduce(callback, initial)
    local carry = initial
    for i, item in ipairs(self.items) do carry = callback(carry, item, i) end
    return carry
end

function Collection:first(callback, default) return Arr.first(self.items, callback, default) end
function Collection:last(callback, default) return Arr.last(self.items, callback, default) end

function Collection:where(key, operator, value)
    if value == nil then operator, value = "=", operator end
    local compare = operators[operator] or error("Unknown operator [" .. tostring(operator) .. "]")
    return self:filter(function(item) return compare(get(item, key), value) end)
end

function Collection:whereIn(key, values)
    return self:filter(function(item) return Arr.contains(values, get(item, key)) end)
end

function Collection:firstWhere(key, operator, value)
    return self:where(key, operator, value):first()
end

function Collection:pluck(key)
    return self:map(function(item) return get(item, key) end)
end

function Collection:contains(needle)
    for i, item in ipairs(self.items) do
        if type(needle) == "function" then
            if needle(item, i) then return true end
        elseif item == needle then
            return true
        end
    end
    return false
end

function Collection:sum(key)
    return self:reduce(function(carry, item)
        return carry + ((key and get(item, key) or item) or 0)
    end, 0)
end

function Collection:avg(key)
    if #self.items == 0 then return nil end
    return self:sum(key) / #self.items
end

function Collection:max(key)
    return self:reduce(function(carry, item)
        local v = key and get(item, key) or item
        if carry == nil or v > carry then return v end
        return carry
    end)
end

function Collection:min(key)
    return self:reduce(function(carry, item)
        local v = key and get(item, key) or item
        if carry == nil or v < carry then return v end
        return carry
    end)
end

function Collection:sort(comparator)
    local out = Arr.copy(self.items)
    table.sort(out, comparator)
    return Collection.new(out)
end

function Collection:sortBy(key, descending)
    -- Decorate-sort-undecorate keeps the sort stable.
    local decorated = {}
    for i, item in ipairs(self.items) do decorated[i] = { get(item, key), i, item } end
    table.sort(decorated, function(a, b)
        if a[1] == b[1] then return a[2] < b[2] end
        if descending then return a[1] > b[1] end
        return a[1] < b[1]
    end)
    local out = {}
    for i, row in ipairs(decorated) do out[i] = row[3] end
    return Collection.new(out)
end

function Collection:sortByDesc(key) return self:sortBy(key, true) end

function Collection:reverse()
    local out = {}
    for i = #self.items, 1, -1 do out[#out + 1] = self.items[i] end
    return Collection.new(out)
end

function Collection:push(...)
    for _, item in ipairs({ ... }) do self.items[#self.items + 1] = item end
    return self
end

function Collection:pop() return table.remove(self.items) end
function Collection:shift() return table.remove(self.items, 1) end

function Collection:merge(items)
    if type(items) == "table" and items.class == Collection then items = items.items end
    local out = Arr.copy(self.items)
    for _, item in ipairs(items) do out[#out + 1] = item end
    return Collection.new(out)
end

function Collection:unique(key)
    local seen, out = {}, {}
    for _, item in ipairs(self.items) do
        local id = key and get(item, key) or item
        if not seen[id] then
            seen[id] = true
            out[#out + 1] = item
        end
    end
    return Collection.new(out)
end

--- Returns a plain table of key => Collection.
function Collection:groupBy(key)
    local groups = {}
    for _, item in ipairs(self.items) do
        local id = get(item, key)
        groups[id] = groups[id] or Collection.new()
        groups[id]:push(item)
    end
    return groups
end

--- Returns a plain table of key => item.
function Collection:keyBy(key)
    local out = {}
    for _, item in ipairs(self.items) do out[get(item, key)] = item end
    return out
end

function Collection:take(n)
    local out = {}
    if n < 0 then
        for i = math.max(1, #self.items + n + 1), #self.items do out[#out + 1] = self.items[i] end
    else
        for i = 1, math.min(n, #self.items) do out[i] = self.items[i] end
    end
    return Collection.new(out)
end

function Collection:skip(n)
    local out = {}
    for i = n + 1, #self.items do out[#out + 1] = self.items[i] end
    return Collection.new(out)
end

function Collection:chunk(size)
    local chunks = {}
    for i = 1, #self.items, size do
        local chunk = {}
        for j = i, math.min(i + size - 1, #self.items) do chunk[#chunk + 1] = self.items[j] end
        chunks[#chunks + 1] = Collection.new(chunk)
    end
    return Collection.new(chunks)
end

function Collection:partition(callback)
    local pass, fail = {}, {}
    for i, item in ipairs(self.items) do
        local bucket = callback(item, i) and pass or fail
        bucket[#bucket + 1] = item
    end
    return Collection.new(pass), Collection.new(fail)
end

function Collection:flatten(depth)
    return Collection.new(Arr.flatten(self:toArray(), depth))
end

function Collection:implode(glue, key)
    local parts = {}
    for i, item in ipairs(self.items) do
        parts[i] = tostring(key and get(item, key) or item)
    end
    return table.concat(parts, glue or "")
end

function Collection:values() return Collection.new(Arr.copy(self.items)) end

function Collection:pipe(callback) return callback(self) end

function Collection:tap(callback)
    callback(self)
    return self
end

function Collection:when(condition, callback, default)
    if condition then return callback(self, condition) or self end
    if default then return default(self, condition) or self end
    return self
end

function Collection:toArray()
    local out = {}
    for i, item in ipairs(self.items) do
        if type(item) == "table" and type(item.toArray) == "function" then
            out[i] = item:toArray()
        else
            out[i] = item
        end
    end
    return out
end

function Collection:toJson(pretty)
    return require("Illuminate.Support.Json").encode(self:toArray(), pretty)
end

function Collection:__tostring() return self:toJson() end

return Collection
