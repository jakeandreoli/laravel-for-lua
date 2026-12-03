--- Illuminate\Cache\Repository with array and file stores.

local class = require("Illuminate.Support.class")
local Json = require("Illuminate.Support.Json")
local Filesystem = require("Illuminate.Filesystem.Filesystem")

-- Array store ---------------------------------------------------------------------

local ArrayStore = class("ArrayStore")

function ArrayStore:__construct() self.storage = {} end

function ArrayStore:get(key)
    local item = self.storage[key]
    if not item then return nil end
    if item.expires and item.expires <= os.time() then
        self.storage[key] = nil
        return nil
    end
    return item.value
end

function ArrayStore:put(key, value, seconds)
    self.storage[key] = { value = value, expires = seconds and (os.time() + seconds) or nil }
    return true
end

function ArrayStore:forget(key)
    local existed = self.storage[key] ~= nil
    self.storage[key] = nil
    return existed
end

function ArrayStore:flush()
    self.storage = {}
    return true
end

-- File store ----------------------------------------------------------------------

local FileStore = class("FileStore")

function FileStore:__construct(directory)
    self.directory = directory
    Filesystem.makeDirectory(directory)
end

function FileStore:path(key)
    return self.directory .. "/" .. key:gsub("[^%w_%-]", function(c) return ("%%%02x"):format(c:byte()) end) .. ".json"
end

function FileStore:get(key)
    local path = self:path(key)
    if not Filesystem.exists(path) then return nil end
    local ok, item = pcall(Json.decode, Filesystem.get(path))
    if not ok or type(item) ~= "table" then return nil end
    if item.expires and item.expires <= os.time() then
        Filesystem.delete(path)
        return nil
    end
    return item.value
end

function FileStore:put(key, value, seconds)
    return Filesystem.put(self:path(key), Json.encode({
        value = value, expires = seconds and (os.time() + seconds) or nil,
    }))
end

function FileStore:forget(key) return Filesystem.delete(self:path(key)) end

function FileStore:flush()
    for _, file in ipairs(Filesystem.files(self.directory, "%.json$")) do
        Filesystem.delete(self.directory .. "/" .. file)
    end
    return true
end

-- Repository ----------------------------------------------------------------------

local Repository = class("CacheRepository")

Repository.ArrayStore = ArrayStore
Repository.FileStore = FileStore

function Repository:__construct(store)
    self.store = store or ArrayStore.new()
end

local function resolve(default)
    if type(default) == "function" then return default() end
    return default
end

function Repository:get(key, default)
    local value = self.store:get(key)
    if value == nil then return resolve(default) end
    return value
end

function Repository:has(key) return self.store:get(key) ~= nil end
function Repository:missing(key) return not self:has(key) end

function Repository:put(key, value, seconds)
    if seconds and seconds <= 0 then return self:forget(key) end
    return self.store:put(key, value, seconds)
end

Repository.set = Repository.put

function Repository:add(key, value, seconds)
    if self:has(key) then return false end
    return self:put(key, value, seconds)
end

function Repository:forever(key, value) return self.store:put(key, value) end

function Repository:remember(key, seconds, callback)
    local value = self.store:get(key)
    if value ~= nil then return value end
    value = callback()
    self:put(key, value, seconds)
    return value
end

function Repository:rememberForever(key, callback) return self:remember(key, nil, callback) end

function Repository:pull(key, default)
    local value = self:get(key, default)
    self:forget(key)
    return value
end

function Repository:increment(key, amount)
    local value = (tonumber(self.store:get(key)) or 0) + (amount or 1)
    self.store:put(key, value)
    return value
end

function Repository:decrement(key, amount) return self:increment(key, -(amount or 1)) end
function Repository:forget(key) return self.store:forget(key) end
function Repository:flush() return self.store:flush() end

return Repository
