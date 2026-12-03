--- .env loading, so your secrets can be committed by accident in two languages.

local Env = { values = {} }

local literals = {
    ["true"] = true, ["(true)"] = true,
    ["false"] = false, ["(false)"] = false,
    ["empty"] = "", ["(empty)"] = "",
}

function Env.parse(contents)
    local out = {}
    for line in contents:gmatch("[^\r\n]+") do
        if not line:match("^%s*#") then
            local key, value = line:match("^%s*([%w_%.]+)%s*=%s*(.-)%s*$")
            if key then
                local quoted = value:match('^"(.*)"$') or value:match("^'(.*)'$")
                if quoted then
                    value = quoted
                else
                    value = value:gsub("%s+#.*$", "")
                end
                out[key] = value
            end
        end
    end
    return out
end

function Env.load(path)
    local file = io.open(path, "r")
    if not file then return false end
    for key, value in pairs(Env.parse(file:read("a"))) do
        Env.values[key] = value
    end
    file:close()
    return true
end

function Env.get(key, default)
    local value = os.getenv(key)
    if value == nil then value = Env.values[key] end
    if value == nil then return default end
    local lower = value:lower()
    if lower == "null" or lower == "(null)" then return default end
    if literals[lower] ~= nil then return literals[lower] end
    return value
end

return Env
