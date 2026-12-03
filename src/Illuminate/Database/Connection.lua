--- Illuminate\Database\Connection

local class = require("Illuminate.Support.class")
local Expression = require("Illuminate.Database.Expression")
local Grammar = require("Illuminate.Database.Query.Grammar")
local QueryBuilder = require("Illuminate.Database.Query.Builder")

local Connection = class("Connection")

function Connection:__construct(config, driver)
    self.config = config or {}
    self.driverName = self.config.driver or "sqlite"
    self.driver = driver or require("Illuminate.Database.Drivers.LuaSql").new(self.config)
    self.queryGrammar = Grammar.new(self.driverName)
    self.queryLog = {}
    self.loggingQueries = false
    self.listeners = {}
    self.transactions = 0
end

function Connection:getDriverName() return self.driverName end
function Connection:getQueryGrammar() return self.queryGrammar end
function Connection:getName() return self.config.name end

function Connection:table(name)
    return QueryBuilder.new(self, self.queryGrammar):from(name)
end

function Connection:query() return QueryBuilder.new(self, self.queryGrammar) end
function Connection:raw(value) return Expression.new(value) end

local function plainBindings(bindings)
    local out = {}
    for i = 1, (bindings and (bindings.n or #bindings) or 0) do out[i] = bindings[i] end
    return out
end

function Connection:run(sql, bindings, callback)
    local started = os.clock()
    local ok, result = pcall(callback)
    if not ok then
        error(("%s (SQL: %s)"):format(tostring(result), self.driver.interpolate
            and self.driver:interpolate(sql, bindings) or sql), 0)
    end
    local elapsed = (os.clock() - started) * 1000
    if self.loggingQueries then
        self.queryLog[#self.queryLog + 1] = { query = sql, bindings = plainBindings(bindings), time = elapsed }
    end
    for _, listener in ipairs(self.listeners) do
        listener({ sql = sql, bindings = plainBindings(bindings), time = elapsed, connection = self })
    end
    return result
end

function Connection:select(sql, bindings)
    return self:run(sql, bindings, function() return self.driver:select(sql, bindings) end)
end

function Connection:selectOne(sql, bindings) return self:select(sql, bindings)[1] end

function Connection:scalar(sql, bindings)
    local row = self:selectOne(sql, bindings)
    if not row then return nil end
    local _, value = next(row)
    return value
end

function Connection:affectingStatement(sql, bindings)
    return self:run(sql, bindings, function() return self.driver:execute(sql, bindings) end)
end

function Connection:statement(sql, bindings)
    self:affectingStatement(sql, bindings)
    return true
end

Connection.insert = Connection.statement
Connection.update = Connection.affectingStatement
Connection.delete = Connection.affectingStatement
Connection.unprepared = Connection.statement

function Connection:lastInsertId() return self.driver:lastInsertId() end

-- Transactions (nested ones use savepoints) -------------------------------------

function Connection:beginTransaction()
    if self.transactions == 0 then
        self.driver:execute("BEGIN")
    else
        self.driver:execute("SAVEPOINT trans" .. (self.transactions + 1))
    end
    self.transactions = self.transactions + 1
end

function Connection:commit()
    if self.transactions == 1 then
        self.driver:execute("COMMIT")
    elseif self.transactions > 1 then
        self.driver:execute("RELEASE SAVEPOINT trans" .. self.transactions)
    end
    self.transactions = math.max(0, self.transactions - 1)
end

function Connection:rollBack()
    if self.transactions == 1 then
        self.driver:execute("ROLLBACK")
    elseif self.transactions > 1 then
        self.driver:execute("ROLLBACK TO SAVEPOINT trans" .. self.transactions)
    end
    self.transactions = math.max(0, self.transactions - 1)
end

function Connection:transactionLevel() return self.transactions end

function Connection:transaction(callback)
    self:beginTransaction()
    local ok, result = pcall(callback, self)
    if not ok then
        self:rollBack()
        error(result, 0)
    end
    self:commit()
    return result
end

-- Introspection ---------------------------------------------------------------

function Connection:enableQueryLog() self.loggingQueries = true end
function Connection:disableQueryLog() self.loggingQueries = false end
function Connection:getQueryLog() return self.queryLog end
function Connection:flushQueryLog() self.queryLog = {} end
function Connection:listen(callback) self.listeners[#self.listeners + 1] = callback end

function Connection:getSchemaBuilder()
    return require("Illuminate.Database.Schema.Builder").new(self)
end

function Connection:disconnect()
    if self.driver.close then self.driver:close() end
end

return Connection
