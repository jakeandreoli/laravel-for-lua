--- Illuminate\Database\DatabaseManager: the thing behind the DB facade.

local class = require("Illuminate.Support.class")
local Connection = require("Illuminate.Database.Connection")
local Expression = require("Illuminate.Database.Expression")

local DatabaseManager = class("DatabaseManager")

function DatabaseManager:__construct(config)
    -- `config` is the "database" config table: { default = ..., connections = { ... } }
    self.config = config or { default = "sqlite", connections = {} }
    self.connections = {}
end

function DatabaseManager:getDefaultConnection() return self.config.default end

function DatabaseManager:setDefaultConnection(name) self.config.default = name end

function DatabaseManager:connection(name)
    name = name or self.config.default
    if not self.connections[name] then
        local config = self.config.connections[name]
        if not config then error(("Database connection [%s] not configured."):format(tostring(name)), 0) end
        config.name = name
        self.connections[name] = Connection.new(config)
    end
    return self.connections[name]
end

function DatabaseManager:purge(name)
    name = name or self.config.default
    if self.connections[name] then
        self.connections[name]:disconnect()
        self.connections[name] = nil
    end
end

function DatabaseManager:raw(value) return Expression.new(value) end

-- Proxy everything else to the default connection.
for _, method in ipairs({
    "table", "query", "select", "selectOne", "scalar", "insert", "update", "delete", "statement",
    "unprepared", "transaction", "beginTransaction", "commit", "rollBack", "transactionLevel",
    "enableQueryLog", "disableQueryLog", "getQueryLog", "flushQueryLog", "listen",
    "getSchemaBuilder", "getDriverName", "lastInsertId",
}) do
    DatabaseManager[method] = function(self, ...)
        local connection = self:connection()
        return connection[method](connection, ...)
    end
end

return DatabaseManager
