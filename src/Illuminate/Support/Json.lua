--- A dependency-free JSON codec. PHP has json_encode; we have this.

local Json = {}

--- Sentinel for JSON null (Lua tables cannot hold nil).
Json.null = setmetatable({}, { __tostring = function() return "null" end })

local escapes = {
    ['"'] = '\\"', ["\\"] = "\\\\", ["\b"] = "\\b", ["\f"] = "\\f",
    ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t",
}

local function encodeString(s)
    return '"' .. s:gsub('[%c"\\]', function(c)
        return escapes[c] or ("\\u%04x"):format(c:byte())
    end) .. '"'
end

local function isList(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n == #t
end

local function encode(value, pretty, indent)
    local kind = type(value)
    if value == nil or value == Json.null then return "null" end
    if kind == "boolean" then return tostring(value) end
    if kind == "number" then
        if value ~= value or value == math.huge or value == -math.huge then return "null" end
        if math.type(value) == "integer" then return tostring(value) end
        if value == math.floor(value) and math.abs(value) < 1e15 then return ("%d"):format(value) end
        return ("%.14g"):format(value)
    end
    if kind == "string" then return encodeString(value) end
    if kind ~= "table" then return encodeString(tostring(value)) end

    if type(value.toArray) == "function" then
        value = value:toArray()
    end

    local nl = pretty and "\n" or ""
    local pad = pretty and string.rep("    ", indent + 1) or ""
    local closePad = pretty and string.rep("    ", indent) or ""
    local parts = {}

    if isList(value) then
        if #value == 0 then return "[]" end
        for i, v in ipairs(value) do parts[i] = pad .. encode(v, pretty, indent + 1) end
        return "[" .. nl .. table.concat(parts, "," .. nl) .. nl .. closePad .. "]"
    end

    local keys = {}
    for k in pairs(value) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for _, k in ipairs(keys) do
        parts[#parts + 1] = pad .. encodeString(tostring(k)) .. (pretty and ": " or ":")
            .. encode(value[k], pretty, indent + 1)
    end
    return "{" .. nl .. table.concat(parts, "," .. nl) .. nl .. closePad .. "}"
end

function Json.encode(value, pretty)
    return encode(value, pretty, 0)
end

local function utf8char(code)
    return utf8.char(code)
end

function Json.decode(str)
    local pos = 1

    local function fail(message)
        error(("JSON syntax error at position %d: %s"):format(pos, message), 0)
    end

    local function skip()
        pos = str:find("[^ \t\r\n]", pos) or #str + 1
    end

    local parseValue

    local function parseString()
        pos = pos + 1
        local out = {}
        while true do
            local c = str:sub(pos, pos)
            if c == "" then fail("unterminated string") end
            if c == '"' then pos = pos + 1; break end
            if c == "\\" then
                local n = str:sub(pos + 1, pos + 1)
                local map = { b = "\b", f = "\f", n = "\n", r = "\r", t = "\t" }
                if n == "u" then
                    local code = tonumber(str:sub(pos + 2, pos + 5), 16)
                    if not code then fail("bad unicode escape") end
                    pos = pos + 6
                    if code >= 0xD800 and code <= 0xDBFF and str:sub(pos, pos + 1) == "\\u" then
                        local low = tonumber(str:sub(pos + 2, pos + 5), 16)
                        if low then
                            code = 0x10000 + ((code - 0xD800) << 10) + (low - 0xDC00)
                            pos = pos + 6
                        end
                    end
                    out[#out + 1] = utf8char(code)
                else
                    out[#out + 1] = map[n] or n
                    pos = pos + 2
                end
            else
                local stop = str:find('["\\]', pos) or fail("unterminated string")
                out[#out + 1] = str:sub(pos, stop - 1)
                pos = stop
            end
        end
        return table.concat(out)
    end

    function parseValue()
        skip()
        local c = str:sub(pos, pos)
        if c == "{" then
            pos = pos + 1
            local obj = {}
            skip()
            if str:sub(pos, pos) == "}" then pos = pos + 1; return obj end
            while true do
                skip()
                if str:sub(pos, pos) ~= '"' then fail("expected string key") end
                local key = parseString()
                skip()
                if str:sub(pos, pos) ~= ":" then fail("expected ':'") end
                pos = pos + 1
                obj[key] = parseValue()
                skip()
                local d = str:sub(pos, pos)
                pos = pos + 1
                if d == "}" then return obj end
                if d ~= "," then fail("expected ',' or '}'") end
            end
        elseif c == "[" then
            pos = pos + 1
            local arr = {}
            skip()
            if str:sub(pos, pos) == "]" then pos = pos + 1; return arr end
            while true do
                arr[#arr + 1] = parseValue()
                skip()
                local d = str:sub(pos, pos)
                pos = pos + 1
                if d == "]" then return arr end
                if d ~= "," then fail("expected ',' or ']'") end
            end
        elseif c == '"' then
            return parseString()
        elseif str:sub(pos, pos + 3) == "true" then
            pos = pos + 4; return true
        elseif str:sub(pos, pos + 4) == "false" then
            pos = pos + 5; return false
        elseif str:sub(pos, pos + 3) == "null" then
            pos = pos + 4; return nil
        end
        local num = str:match("^-?%d+%.?%d*[eE]?[+-]?%d*", pos)
        if not num or num == "" then fail("unexpected character '" .. c .. "'") end
        pos = pos + #num
        return math.tointeger(tonumber(num)) or tonumber(num)
    end

    local value = parseValue()
    skip()
    if pos <= #str then fail("trailing garbage") end
    return value
end

return Json
