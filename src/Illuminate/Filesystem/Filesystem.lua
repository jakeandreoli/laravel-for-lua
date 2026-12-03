--- Illuminate\Filesystem\Filesystem
--
-- Stock Lua cannot list a directory. We shell out for that, like animals.

local Filesystem = {}

local function shellQuote(path)
    return "'" .. tostring(path):gsub("'", "'\\''") .. "'"
end

function Filesystem.exists(path)
    local file = io.open(path, "r")
    if file then
        file:close()
        return true
    end
    return false
end

function Filesystem.get(path)
    local file, err = io.open(path, "rb")
    if not file then error("File does not exist at path " .. path .. " (" .. tostring(err) .. ")", 0) end
    local contents = file:read("a")
    file:close()
    return contents
end

function Filesystem.put(path, contents)
    local file, err = io.open(path, "wb")
    if not file then error("Unable to write file at path " .. path .. " (" .. tostring(err) .. ")", 0) end
    file:write(contents)
    file:close()
    return true
end

function Filesystem.append(path, contents)
    local file, err = io.open(path, "ab")
    if not file then error("Unable to write file at path " .. path .. " (" .. tostring(err) .. ")", 0) end
    file:write(contents)
    file:close()
    return true
end

function Filesystem.delete(path) return os.remove(path) ~= nil end

function Filesystem.isDirectory(path)
    local ok, _, code = os.rename(path, path)
    if not ok and code ~= 13 then return false end
    local file = io.open(path .. "/.", "r")
    if file then
        file:close()
        return true
    end
    return false
end

function Filesystem.makeDirectory(path)
    return os.execute("mkdir -p " .. shellQuote(path)) == true
end

--- List file names (not paths) in a directory, sorted.
function Filesystem.files(directory, pattern)
    local out = {}
    local handle = io.popen("ls -1 " .. shellQuote(directory) .. " 2>/dev/null")
    if not handle then return out end
    for name in handle:lines() do
        if not pattern or name:match(pattern) then out[#out + 1] = name end
    end
    handle:close()
    table.sort(out)
    return out
end

function Filesystem.dirname(path) return path:match("^(.*)/[^/]*$") or "." end
function Filesystem.basename(path) return path:match("([^/]+)$") or path end

return Filesystem
