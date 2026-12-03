--- A driver adapter on top of LuaSQL (luasql.sqlite3, luasql.mysql,
--- luasql.postgres). LuaSQL has no prepared statements, so bindings are
--- escaped and interpolated here, in one place.

local class = require("Illuminate.Support.class")

local LuaSql = class("LuaSqlDriver")

local modules = {
    sqlite = { "luasql.sqlite3", "sqlite3" },
    mysql = { "luasql.mysql", "mysql" },
    pgsql = { "luasql.postgres", "postgres" },
}

function LuaSql:__construct(config)
    local definition = modules[config.driver] or error("Unsupported database driver [" .. tostring(config.driver) .. "].", 0)
    local ok, luasql = pcall(require, definition[1])
    if not ok then
        error(("Database driver [%s] requires the %s module (luarocks install luasql-%s)."):format(
            config.driver, definition[1], definition[2]), 0)
    end
    self.config = config
    self.env = luasql[definition[2]]()

    local connection, err
    if config.driver == "sqlite" then
        connection, err = self.env:connect(config.database or ":memory:")
    else
        connection, err = self.env:connect(config.database, config.username, config.password,
            config.host or "127.0.0.1", config.port)
    end
    if not connection then error("Could not connect to database: " .. tostring(err), 0) end
    self.connection = connection

    if config.driver == "sqlite" and config.foreign_key_constraints ~= false then
        self.connection:execute("PRAGMA foreign_keys = ON")
    end
end

function LuaSql:quote(value)
    local kind = type(value)
    if value == nil then return "NULL" end
    if kind == "boolean" then return value and "1" or "0" end
    if kind == "number" then
        if math.type(value) == "integer" then return tostring(value) end
        if value == math.floor(value) and math.abs(value) < 1e15 then return ("%d"):format(value) end
        return ("%.14g"):format(value)
    end
    return "'" .. self.connection:escape(tostring(value)) .. "'"
end

--- Replace ? placeholders that sit outside of string literals.
function LuaSql:interpolate(sql, bindings)
    if not bindings or bindings.n == 0 or (not bindings.n and #bindings == 0) then
        if not sql:find("?", 1, true) then return sql end
    end
    bindings = bindings or {}
    local out, index, pos, length = {}, 0, 1, #sql
    while pos <= length do
        local c = sql:sub(pos, pos)
        if c == "'" or c == '"' or c == "`" then
            local stop = pos + 1
            while stop <= length do
                if sql:sub(stop, stop) == c then
                    if sql:sub(stop + 1, stop + 1) == c then stop = stop + 1 else break end
                end
                stop = stop + 1
            end
            out[#out + 1] = sql:sub(pos, stop)
            pos = stop + 1
        elseif c == "?" then
            index = index + 1
            out[#out + 1] = self:quote(bindings[index])
            pos = pos + 1
        else
            local stop = sql:find("['\"`?]", pos) or length + 1
            out[#out + 1] = sql:sub(pos, stop - 1)
            pos = stop
        end
    end
    return table.concat(out)
end

function LuaSql:run(sql, bindings)
    local result, err = self.connection:execute(self:interpolate(sql, bindings))
    if result == nil then error(tostring(err), 0) end
    return result
end

function LuaSql:select(sql, bindings)
    local cursor = self:run(sql, bindings)
    local rows = {}
    if type(cursor) == "number" then return rows end
    local row = cursor:fetch({}, "a")
    while row do
        rows[#rows + 1] = row
        row = cursor:fetch({}, "a")
    end
    cursor:close()
    return rows
end

function LuaSql:execute(sql, bindings)
    local result = self:run(sql, bindings)
    if type(result) == "number" then return math.tointeger(result) or result end
    result:close()
    return 0
end

function LuaSql:lastInsertId()
    if self.connection.getlastautoid then
        local id = self.connection:getlastautoid()
        return math.tointeger(id) or id
    end
    local rows = self:select("select lastval() as id")
    return rows[1] and math.tointeger(rows[1].id)
end

function LuaSql:close()
    self.connection:close()
    self.env:close()
end

return LuaSql
