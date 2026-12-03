--- Illuminate\Support\Arr. In Lua everything is an array. And a map. Good luck.

local Arr = {}

local function segments(key)
    local out = {}
    for part in tostring(key):gmatch("[^%.]+") do
        out[#out + 1] = tonumber(part) or part
    end
    return out
end

function Arr.isList(t)
    if type(t) ~= "table" then return false end
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n == #t
end

function Arr.get(t, key, default)
    if key == nil then return t end
    if type(t) ~= "table" then return default end
    if t[key] ~= nil then return t[key] end
    local current = t
    for _, segment in ipairs(segments(key)) do
        if type(current) ~= "table" then return default end
        current = current[segment]
        if current == nil then return default end
    end
    return current
end

function Arr.set(t, key, value)
    local parts = segments(key)
    local current = t
    for i = 1, #parts - 1 do
        if type(current[parts[i]]) ~= "table" then current[parts[i]] = {} end
        current = current[parts[i]]
    end
    current[parts[#parts]] = value
    return t
end

function Arr.has(t, key)
    local sentinel = {}
    return Arr.get(t, key, sentinel) ~= sentinel
end

function Arr.forget(t, key)
    local parts = segments(key)
    local current = t
    for i = 1, #parts - 1 do
        current = current[parts[i]]
        if type(current) ~= "table" then return t end
    end
    current[parts[#parts]] = nil
    return t
end

function Arr.only(t, keys)
    local out = {}
    for _, k in ipairs(keys) do out[k] = t[k] end
    return out
end

function Arr.except(t, keys)
    local skip, out = {}, {}
    for _, k in ipairs(keys) do skip[k] = true end
    for k, v in pairs(t) do
        if not skip[k] then out[k] = v end
    end
    return out
end

function Arr.keys(t)
    local out = {}
    for k in pairs(t) do out[#out + 1] = k end
    table.sort(out, function(a, b) return tostring(a) < tostring(b) end)
    return out
end

function Arr.values(t)
    local out = {}
    for _, k in ipairs(Arr.keys(t)) do out[#out + 1] = t[k] end
    return out
end

function Arr.first(t, callback, default)
    for i, v in ipairs(t) do
        if not callback or callback(v, i) then return v end
    end
    return default
end

function Arr.last(t, callback, default)
    for i = #t, 1, -1 do
        if not callback or callback(t[i], i) then return t[i] end
    end
    return default
end

function Arr.wrap(value)
    if value == nil then return {} end
    if type(value) == "table" then return value end
    return { value }
end

function Arr.merge(...)
    local out = {}
    for _, t in ipairs({ ... }) do
        if Arr.isList(t) then
            for _, v in ipairs(t) do out[#out + 1] = v end
        else
            for k, v in pairs(t) do out[k] = v end
        end
    end
    return out
end

function Arr.flatten(t, depth)
    local out = {}
    local function walk(items, level)
        for _, v in ipairs(items) do
            if type(v) == "table" and Arr.isList(v) and (not depth or level < depth) then
                walk(v, level + 1)
            else
                out[#out + 1] = v
            end
        end
    end
    walk(t, 0)
    return out
end

function Arr.pluck(t, key)
    local out = {}
    for _, item in ipairs(t) do out[#out + 1] = Arr.get(item, key) end
    return out
end

function Arr.dot(t, prefix, out)
    out, prefix = out or {}, prefix or ""
    for k, v in pairs(t) do
        if type(v) == "table" and next(v) ~= nil then
            Arr.dot(v, prefix .. k .. ".", out)
        else
            out[prefix .. k] = v
        end
    end
    return out
end

function Arr.contains(t, value)
    for _, v in pairs(t) do
        if v == value then return true end
    end
    return false
end

function Arr.copy(t)
    local out = {}
    for k, v in pairs(t) do out[k] = v end
    return out
end

return Arr
