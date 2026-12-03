--- Illuminate\Support\Str, minus the multibyte anxiety.

local Str = {}

local function escapePattern(s)
    return (s:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"))
end
Str.escapePattern = escapePattern

local function words(value)
    value = tostring(value)
    value = value:gsub("(%l)(%u)", "%1 %2"):gsub("(%u+)(%u%l)", "%1 %2"):gsub("[_%-]+", " ")
    local out = {}
    for w in value:gmatch("%S+") do out[#out + 1] = w end
    return out
end

function Str.lower(value) return tostring(value):lower() end
function Str.upper(value) return tostring(value):upper() end
function Str.length(value) return #tostring(value) end
function Str.ucfirst(value) return (tostring(value):gsub("^%l", string.upper)) end
function Str.lcfirst(value) return (tostring(value):gsub("^%u", string.lower)) end
function Str.trim(value) return (tostring(value):gsub("^%s+", ""):gsub("%s+$", "")) end

function Str.title(value)
    return (tostring(value):lower():gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end))
end

function Str.headline(value)
    local parts = words(value)
    for i, w in ipairs(parts) do parts[i] = Str.ucfirst(w) end
    return table.concat(parts, " ")
end

function Str.snake(value, delimiter)
    local parts = words(value)
    for i, w in ipairs(parts) do parts[i] = w:lower() end
    return table.concat(parts, delimiter or "_")
end

function Str.kebab(value) return Str.snake(value, "-") end

function Str.studly(value)
    local parts = words(value)
    for i, w in ipairs(parts) do parts[i] = Str.ucfirst(w) end
    return table.concat(parts)
end

function Str.camel(value) return Str.lcfirst(Str.studly(value)) end

function Str.slug(value, separator)
    separator = separator or "-"
    local s = tostring(value):lower():gsub("[^%w%s_%-]", ""):gsub("[%s_%-]+", separator)
    local sep = escapePattern(separator)
    return (s:gsub("^" .. sep, ""):gsub(sep .. "$", ""))
end

function Str.startsWith(haystack, needles)
    if type(needles) ~= "table" then needles = { needles } end
    for _, n in ipairs(needles) do
        if n ~= "" and haystack:sub(1, #n) == n then return true end
    end
    return false
end

function Str.endsWith(haystack, needles)
    if type(needles) ~= "table" then needles = { needles } end
    for _, n in ipairs(needles) do
        if n ~= "" and haystack:sub(-#n) == n then return true end
    end
    return false
end

function Str.contains(haystack, needles)
    if type(needles) ~= "table" then needles = { needles } end
    for _, n in ipairs(needles) do
        if n ~= "" and haystack:find(n, 1, true) then return true end
    end
    return false
end

function Str.before(subject, search)
    local i = subject:find(search, 1, true)
    return i and subject:sub(1, i - 1) or subject
end

function Str.after(subject, search)
    local _, j = subject:find(search, 1, true)
    return j and subject:sub(j + 1) or subject
end

function Str.afterLast(subject, search)
    local last, from = nil, 1
    while true do
        local _, j = subject:find(search, from, true)
        if not j then break end
        last, from = j, j + 1
    end
    return last and subject:sub(last + 1) or subject
end

function Str.beforeLast(subject, search)
    local last, from = nil, 1
    while true do
        local i, j = subject:find(search, from, true)
        if not i then break end
        last, from = i, j + 1
    end
    return last and subject:sub(1, last - 1) or subject
end

function Str.between(subject, from, to)
    return Str.beforeLast(Str.after(subject, from), to)
end

function Str.replace(search, replace, subject)
    return (subject:gsub(escapePattern(search), (replace:gsub("%%", "%%%%"))))
end

function Str.start(value, prefix)
    return Str.startsWith(value, prefix) and value or prefix .. value
end

function Str.finish(value, cap)
    return Str.endsWith(value, cap) and value or value .. cap
end

function Str.limit(value, limit, ending)
    limit = limit or 100
    if #value <= limit then return value end
    return Str.trim(value:sub(1, limit)) .. (ending or "...")
end

function Str.split(value, delimiter)
    local out, from = {}, 1
    while true do
        local i, j = value:find(delimiter, from, true)
        if not i then break end
        out[#out + 1] = value:sub(from, i - 1)
        from = j + 1
    end
    out[#out + 1] = value:sub(from)
    return out
end

--- Wildcard match: Str.is("users.*", "users.index")
function Str.is(pattern, value)
    if pattern == value then return true end
    local p = "^" .. escapePattern(pattern):gsub("%%%*", ".*") .. "$"
    return value:match(p) ~= nil
end

function Str.random(length)
    local alphabet = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
    local out = {}
    for i = 1, length or 16 do
        local n = math.random(#alphabet)
        out[i] = alphabet:sub(n, n)
    end
    return table.concat(out)
end

function Str.uuid()
    return (("xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx"):gsub("[xy]", function(c)
        local v = c == "x" and math.random(0, 15) or math.random(8, 11)
        return ("%x"):format(v)
    end))
end

local irregular = {
    person = "people", child = "children", man = "men", woman = "women",
    mouse = "mice", goose = "geese", foot = "feet", tooth = "teeth", ox = "oxen",
}
local uncountable = {
    sheep = true, fish = true, series = true, species = true, money = true,
    information = true, equipment = true, rice = true, data = true, news = true,
}

function Str.plural(value, count)
    if count == 1 then return value end
    local lower = value:lower()
    if uncountable[lower] then return value end
    if irregular[lower] then
        return value:sub(1, 1) .. irregular[lower]:sub(2)
    end
    if lower:match("[^aeiou]y$") then return value:sub(1, -2) .. "ies" end
    if lower:match("[sxz]$") or lower:match("[cs]h$") then return value .. "es" end
    if lower:match("[^f]fe$") then return value:sub(1, -3) .. "ves" end
    return value .. "s"
end

function Str.singular(value)
    local lower = value:lower()
    if uncountable[lower] then return value end
    for single, plural in pairs(irregular) do
        if lower == plural then return value:sub(1, 1) .. single:sub(2) end
    end
    if lower:match("ies$") then return value:sub(1, -4) .. "y" end
    if lower:match("[sxz]es$") or lower:match("[cs]hes$") then return value:sub(1, -3) end
    if lower:match("ves$") then return value:sub(1, -4) .. "fe" end
    if lower:match("[^s]s$") then return value:sub(1, -2) end
    return value
end

--- HTML-escape, as used by {{ }} in Blade.
function Str.e(value)
    if value == nil then return "" end
    return (tostring(value):gsub("[&<>\"']", {
        ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;", ["'"] = "&#039;",
    }))
end

return Str
