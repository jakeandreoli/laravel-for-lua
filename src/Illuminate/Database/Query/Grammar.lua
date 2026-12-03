--- Illuminate\Database\Query\Grammars\Grammar

local class = require("Illuminate.Support.class")
local Expression = require("Illuminate.Database.Expression")

local Grammar = class("QueryGrammar")

function Grammar:__construct(driver)
    self.driver = driver or "sqlite"
    self.quoteChar = self.driver == "mysql" and "`" or '"'
end

function Grammar:wrapSegment(segment)
    if segment == "*" then return segment end
    local q = self.quoteChar
    return q .. segment:gsub(q, q .. q) .. q
end

--- Wrap "users.id as uid" → "users"."id" as "uid"
function Grammar:wrap(value)
    if Expression.is(value) then return value:getValue() end
    value = tostring(value)
    local column, alias = value:match("^(.-)%s+[aA][sS]%s+(.+)$")
    if column then return self:wrap(column) .. " as " .. self:wrapSegment(alias) end
    local parts = {}
    for segment in value:gmatch("[^%.]+") do parts[#parts + 1] = self:wrapSegment(segment) end
    return table.concat(parts, ".")
end

function Grammar:columnize(columns)
    local out = {}
    for i, column in ipairs(columns) do out[i] = self:wrap(column) end
    return table.concat(out, ", ")
end

function Grammar:parameter(value, bindings)
    if Expression.is(value) then return value:getValue() end
    bindings.n = bindings.n + 1
    bindings[bindings.n] = value
    return "?"
end

function Grammar:parameterize(values, bindings)
    local out = {}
    for i = 1, #values do out[i] = self:parameter(values[i], bindings) end
    return table.concat(out, ", ")
end

function Grammar:compileWheres(wheres, bindings)
    local parts = {}
    for i, where in ipairs(wheres) do
        local sql
        local kind = where.type
        if kind == "basic" then
            sql = self:wrap(where.column) .. " " .. where.operator .. " " .. self:parameter(where.value, bindings)
        elseif kind == "column" then
            sql = self:wrap(where.first) .. " " .. where.operator .. " " .. self:wrap(where.second)
        elseif kind == "null" then
            sql = self:wrap(where.column) .. (where.negate and " is not null" or " is null")
        elseif kind == "in" then
            if #where.values == 0 then
                sql = where.negate and "1 = 1" or "0 = 1"
            else
                sql = self:wrap(where.column) .. (where.negate and " not in (" or " in (")
                    .. self:parameterize(where.values, bindings) .. ")"
            end
        elseif kind == "between" then
            sql = self:wrap(where.column) .. (where.negate and " not between " or " between ")
                .. self:parameter(where.values[1], bindings) .. " and " .. self:parameter(where.values[2], bindings)
        elseif kind == "nested" then
            sql = "(" .. self:compileWheres(where.query.wheres, bindings) .. ")"
        elseif kind == "raw" then
            sql = where.sql
            for _, binding in ipairs(where.bindings or {}) do self:parameter(binding, bindings) end
        elseif kind == "exists" then
            sql = (where.negate and "not exists (" or "exists (") .. self:compileSelect(where.query, bindings) .. ")"
        else
            error("Unknown where type [" .. tostring(kind) .. "]")
        end
        parts[#parts + 1] = (i > 1 and (where.boolean .. " ") or "") .. sql
    end
    return table.concat(parts, " ")
end

function Grammar:compileSelect(query, bindings)
    local sql = {}

    if query.aggregate then
        local column = query.aggregate.column
        local target = column == "*" and "*" or self:wrap(column)
        if query.distinctFlag and column ~= "*" then target = "distinct " .. target end
        sql[#sql + 1] = ("select %s(%s) as aggregate"):format(query.aggregate.fn, target)
    else
        local columns = #query.columns > 0 and self:columnize(query.columns) or "*"
        sql[#sql + 1] = (query.distinctFlag and "select distinct " or "select ") .. columns
        for _, binding in ipairs(query.selectBindings) do self:parameter(binding, bindings) end
    end

    sql[#sql + 1] = "from " .. self:wrap(query.fromTable)

    for _, join in ipairs(query.joins) do
        local clause = join.type .. " join " .. self:wrap(join.table)
        if join.type ~= "cross" then
            clause = clause .. " on " .. self:compileWheres(join.clause.wheres, bindings)
        end
        sql[#sql + 1] = clause
    end

    if #query.wheres > 0 then
        sql[#sql + 1] = "where " .. self:compileWheres(query.wheres, bindings)
    end
    if #query.groups > 0 then
        sql[#sql + 1] = "group by " .. self:columnize(query.groups)
    end
    if #query.havings > 0 then
        sql[#sql + 1] = "having " .. self:compileWheres(query.havings, bindings)
    end
    if #query.orders > 0 and not query.aggregate then
        local orders = {}
        for i, order in ipairs(query.orders) do
            if order.raw then
                orders[i] = order.raw
            elseif order.random then
                orders[i] = self.driver == "mysql" and "RAND()" or "RANDOM()"
            else
                orders[i] = self:wrap(order.column) .. " " .. order.direction
            end
        end
        sql[#sql + 1] = "order by " .. table.concat(orders, ", ")
    end
    if not query.aggregate then
        if query.limitValue then
            sql[#sql + 1] = "limit " .. math.floor(query.limitValue)
        elseif query.offsetValue then
            -- SQLite and MySQL both insist on a LIMIT before OFFSET.
            sql[#sql + 1] = self.driver == "pgsql" and "" or
                (self.driver == "mysql" and "limit 18446744073709551615" or "limit -1")
        end
        if query.offsetValue then
            sql[#sql + 1] = "offset " .. math.floor(query.offsetValue)
        end
    end

    local out = {}
    for _, part in ipairs(sql) do
        if part ~= "" then out[#out + 1] = part end
    end
    return table.concat(out, " ")
end

local function sortedKeys(row)
    local keys = {}
    for key in pairs(row) do keys[#keys + 1] = key end
    table.sort(keys)
    return keys
end

function Grammar:compileInsert(query, rows, bindings)
    local table_ = self:wrap(query.fromTable)
    if #rows == 0 or next(rows[1]) == nil then
        return "insert into " .. table_ .. " default values"
    end
    local columns = sortedKeys(rows[1])
    local groups = {}
    for i, row in ipairs(rows) do
        local values = {}
        for j, column in ipairs(columns) do values[j] = self:parameter(row[column], bindings) end
        groups[i] = "(" .. table.concat(values, ", ") .. ")"
    end
    return ("insert into %s (%s) values %s"):format(table_, self:columnize(columns), table.concat(groups, ", "))
end

function Grammar:compileUpdate(query, values, bindings)
    local sets = {}
    for _, column in ipairs(sortedKeys(values)) do
        sets[#sets + 1] = self:wrap(column) .. " = " .. self:parameter(values[column], bindings)
    end
    local sql = ("update %s set %s"):format(self:wrap(query.fromTable), table.concat(sets, ", "))
    if #query.wheres > 0 then sql = sql .. " where " .. self:compileWheres(query.wheres, bindings) end
    return sql
end

function Grammar:compileDelete(query, bindings)
    local sql = "delete from " .. self:wrap(query.fromTable)
    if #query.wheres > 0 then sql = sql .. " where " .. self:compileWheres(query.wheres, bindings) end
    return sql
end

function Grammar:compileTruncate(query)
    if self.driver == "sqlite" then return "delete from " .. self:wrap(query.fromTable) end
    return "truncate table " .. self:wrap(query.fromTable)
end

return Grammar
