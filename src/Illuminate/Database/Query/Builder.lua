--- Illuminate\Database\Query\Builder

local class = require("Illuminate.Support.class")
local Arr = require("Illuminate.Support.Arr")
local Collection = require("Illuminate.Support.Collection")
local Expression = require("Illuminate.Database.Expression")

local Builder = class("QueryBuilder")

local operators = {
    ["="] = true, ["<"] = true, [">"] = true, ["<="] = true, [">="] = true,
    ["<>"] = true, ["!="] = true, ["like"] = true, ["not like"] = true,
    ["ilike"] = true, ["is"] = true, ["is not"] = true, ["glob"] = true,
}

function Builder:__construct(connection, grammar)
    self.connection = connection
    self.grammar = grammar or connection:getQueryGrammar()
    self.columns = {}
    self.selectBindings = {}
    self.joins = {}
    self.wheres = {}
    self.groups = {}
    self.havings = {}
    self.orders = {}
end

function Builder:newQuery()
    return Builder.new(self.connection, self.grammar)
end

function Builder:clone()
    local copy = self:newQuery()
    for key, value in pairs(self) do
        if type(value) == "table" and key ~= "connection" and key ~= "grammar" then
            copy[key] = Arr.copy(value)
        else
            copy[key] = value
        end
    end
    return copy
end

-- Select / from ---------------------------------------------------------------

function Builder:from(table_)
    self.fromTable = table_
    return self
end

function Builder:select(...)
    self.columns = Arr.flatten({ ... })
    return self
end

function Builder:addSelect(...)
    for _, column in ipairs(Arr.flatten({ ... })) do self.columns[#self.columns + 1] = column end
    return self
end

function Builder:selectRaw(expression, bindings)
    self.columns[#self.columns + 1] = Expression.new(expression)
    for _, binding in ipairs(bindings or {}) do
        self.selectBindings[#self.selectBindings + 1] = binding
    end
    return self
end

function Builder:distinct()
    self.distinctFlag = true
    return self
end

-- Joins -----------------------------------------------------------------------

function Builder:join(table_, first, operator, second, kind)
    local clause = self:newQuery()
    if type(first) == "function" then
        clause.on = function(q, a, op, b) return q:whereColumn(a, op, b) end
        clause.orOn = function(q, a, op, b) return q:orWhereColumn(a, op, b) end
        first(clause)
    else
        if second == nil then operator, second = "=", operator end
        clause:whereColumn(first, operator, second)
    end
    self.joins[#self.joins + 1] = { type = kind or "inner", table = table_, clause = clause }
    return self
end

function Builder:leftJoin(table_, first, operator, second)
    return self:join(table_, first, operator, second, "left")
end

function Builder:rightJoin(table_, first, operator, second)
    return self:join(table_, first, operator, second, "right")
end

function Builder:crossJoin(table_)
    self.joins[#self.joins + 1] = { type = "cross", table = table_ }
    return self
end

-- Wheres ----------------------------------------------------------------------

local function addWhere(self, where, boolean)
    where.boolean = boolean or "and"
    self.wheres[#self.wheres + 1] = where
    return self
end

function Builder:where(column, operator, value, boolean)
    if type(column) == "function" then
        local nested = self:newQuery()
        column(nested)
        if #nested.wheres == 0 then return self end
        return addWhere(self, { type = "nested", query = nested }, boolean)
    end

    if type(column) == "table" and not Expression.is(column) then
        local nested = self:newQuery()
        for _, key in ipairs(Arr.keys(column)) do
            local condition = column[key]
            if type(key) == "number" then
                nested:where(table.unpack(condition))
            else
                nested:where(key, "=", condition)
            end
        end
        return addWhere(self, { type = "nested", query = nested }, boolean)
    end

    if value == nil and not (type(operator) == "string" and operators[operator:lower()]) then
        operator, value = "=", operator
    end
    if value == nil then
        return addWhere(self, { type = "null", column = column, negate = operator ~= "=" }, boolean)
    end
    if not operators[tostring(operator):lower()] then
        error(("Illegal operator [%s]."):format(tostring(operator)), 0)
    end
    return addWhere(self, { type = "basic", column = column, operator = operator, value = value }, boolean)
end

function Builder:orWhere(column, operator, value)
    return self:where(column, operator, value, "or")
end

function Builder:whereNot(column, operator, value)
    if value == nil then operator, value = "=", operator end
    local inverse = { ["="] = "!=", ["!="] = "=", ["<>"] = "=", ["<"] = ">=", [">"] = "<=", ["<="] = ">", [">="] = "<" }
    return self:where(column, inverse[operator] or error("Cannot negate operator [" .. operator .. "]."), value)
end

function Builder:whereColumn(first, operator, second, boolean)
    if second == nil then operator, second = "=", operator end
    return addWhere(self, { type = "column", first = first, operator = operator, second = second }, boolean)
end

function Builder:orWhereColumn(first, operator, second)
    return self:whereColumn(first, operator, second, "or")
end

function Builder:whereIn(column, values, boolean, negate)
    if type(values) == "table" and values.class == Collection then values = values:all() end
    return addWhere(self, { type = "in", column = column, values = values, negate = negate }, boolean)
end

function Builder:whereNotIn(column, values) return self:whereIn(column, values, "and", true) end
function Builder:orWhereIn(column, values) return self:whereIn(column, values, "or") end

function Builder:whereNull(column, boolean, negate)
    return addWhere(self, { type = "null", column = column, negate = negate }, boolean)
end

function Builder:whereNotNull(column) return self:whereNull(column, "and", true) end
function Builder:orWhereNull(column) return self:whereNull(column, "or") end

function Builder:whereBetween(column, values, boolean, negate)
    return addWhere(self, { type = "between", column = column, values = values, negate = negate }, boolean)
end

function Builder:whereNotBetween(column, values) return self:whereBetween(column, values, "and", true) end

function Builder:whereLike(column, value) return self:where(column, "like", value) end

function Builder:whereRaw(sql, bindings, boolean)
    return addWhere(self, { type = "raw", sql = sql, bindings = bindings }, boolean)
end

function Builder:orWhereRaw(sql, bindings) return self:whereRaw(sql, bindings, "or") end

function Builder:whereExists(callback, boolean, negate)
    local query = self:newQuery()
    callback(query)
    return addWhere(self, { type = "exists", query = query, negate = negate }, boolean)
end

function Builder:whereNotExists(callback) return self:whereExists(callback, "and", true) end

function Builder:when(condition, callback, default)
    if condition then return callback(self, condition) or self end
    if default then return default(self, condition) or self end
    return self
end

function Builder:tap(callback)
    callback(self)
    return self
end

-- Grouping / ordering / limits ------------------------------------------------

function Builder:groupBy(...)
    for _, column in ipairs(Arr.flatten({ ... })) do self.groups[#self.groups + 1] = column end
    return self
end

function Builder:having(column, operator, value)
    if value == nil then operator, value = "=", operator end
    self.havings[#self.havings + 1] = {
        type = "basic", column = column, operator = operator, value = value, boolean = "and",
    }
    return self
end

function Builder:havingRaw(sql, bindings)
    self.havings[#self.havings + 1] = { type = "raw", sql = sql, bindings = bindings, boolean = "and" }
    return self
end

function Builder:orderBy(column, direction)
    direction = (direction or "asc"):lower()
    if direction ~= "asc" and direction ~= "desc" then
        error('Order direction must be "asc" or "desc".', 0)
    end
    self.orders[#self.orders + 1] = { column = column, direction = direction }
    return self
end

function Builder:orderByDesc(column) return self:orderBy(column, "desc") end
function Builder:latest(column) return self:orderBy(column or "created_at", "desc") end
function Builder:oldest(column) return self:orderBy(column or "created_at", "asc") end

function Builder:orderByRaw(sql)
    self.orders[#self.orders + 1] = { raw = sql }
    return self
end

function Builder:inRandomOrder()
    self.orders[#self.orders + 1] = { random = true }
    return self
end

function Builder:reorder()
    self.orders = {}
    return self
end

function Builder:limit(value)
    if value >= 0 then self.limitValue = value end
    return self
end

function Builder:offset(value)
    self.offsetValue = math.max(0, value)
    return self
end

Builder.take = Builder.limit
Builder.skip = Builder.offset

function Builder:forPage(page, perPage)
    perPage = perPage or 15
    return self:offset((page - 1) * perPage):limit(perPage)
end

-- Compilation -----------------------------------------------------------------

function Builder:toSql()
    local bindings = { n = 0 }
    return self.grammar:compileSelect(self, bindings), bindings
end

function Builder:getBindings()
    local _, bindings = self:toSql()
    local out = {}
    for i = 1, bindings.n do out[i] = bindings[i] end
    return out
end

-- Retrieval -------------------------------------------------------------------

function Builder:getRows(columns)
    local original = self.columns
    if columns and #self.columns == 0 then self.columns = Arr.wrap(columns) end
    local sql, bindings = self:toSql()
    self.columns = original
    return self.connection:select(sql, bindings)
end

function Builder:get(columns)
    return Collection.new(self:getRows(columns))
end

function Builder:first(columns)
    local limit = self.limitValue
    self.limitValue = 1
    local rows = self:getRows(columns)
    self.limitValue = limit
    return rows[1]
end

function Builder:find(id, columns)
    return self:where("id", "=", id):first(columns)
end

function Builder:value(column)
    local row = self:first({ column })
    if not row then return nil end
    local key = tostring(column):match("([%w_]+)$")
    return row[key]
end

function Builder:pluck(column)
    local key = tostring(column):match("([%w_]+)$")
    local out = {}
    for _, row in ipairs(self:getRows({ column })) do out[#out + 1] = row[key] end
    return Collection.new(out)
end

function Builder:runAggregate(fn, column)
    local query = self:clone()
    query.aggregate = { fn = fn, column = column or "*" }
    local bindings = { n = 0 }
    local sql
    if #query.groups > 0 or query.limitValue or query.offsetValue then
        -- Aggregate over the full sub-select so grouping and limits hold.
        query.aggregate = nil
        local inner = self.grammar:compileSelect(query, bindings)
        local target = (column and column ~= "*") and self.grammar:wrap(column) or "*"
        sql = ("select %s(%s) as aggregate from (%s) as temp_table"):format(fn, target, inner)
    else
        sql = self.grammar:compileSelect(query, bindings)
    end
    local rows = self.connection:select(sql, bindings)
    return rows[1] and rows[1].aggregate
end

function Builder:count(column)
    return math.tointeger(tonumber(self:runAggregate("count", column)) or 0) or 0
end

function Builder:max(column) return self:runAggregate("max", column) end
function Builder:min(column) return self:runAggregate("min", column) end
function Builder:sum(column) return self:runAggregate("sum", column) or 0 end
function Builder:avg(column) return self:runAggregate("avg", column) end
function Builder:exists() return self:count() > 0 end
function Builder:doesntExist() return not self:exists() end

function Builder:paginate(perPage, page)
    perPage, page = perPage or 15, math.max(1, page or 1)
    local total = self:count()
    local items = self:clone():forPage(page, perPage):get()
    return {
        data = items,
        total = total,
        per_page = perPage,
        current_page = page,
        last_page = math.max(1, math.ceil(total / perPage)),
        from = total > 0 and (page - 1) * perPage + 1 or nil,
        to = total > 0 and (page - 1) * perPage + items:count() or nil,
    }
end

function Builder:chunk(count, callback)
    local page = 1
    while true do
        local results = self:clone():forPage(page, count):get()
        if results:isEmpty() then break end
        if callback(results, page) == false then return false end
        if results:count() < count then break end
        page = page + 1
    end
    return true
end

-- Writes ----------------------------------------------------------------------

function Builder:insert(values)
    if next(values) == nil then return true end
    if not Arr.isList(values) or type(values[1]) ~= "table" then values = { values } end
    local bindings = { n = 0 }
    local sql = self.grammar:compileInsert(self, values, bindings)
    self.connection:insert(sql, bindings)
    return true
end

function Builder:insertGetId(values)
    local bindings = { n = 0 }
    local sql = self.grammar:compileInsert(self, { values }, bindings)
    self.connection:insert(sql, bindings)
    return self.connection:lastInsertId()
end

function Builder:update(values)
    local bindings = { n = 0 }
    local sql = self.grammar:compileUpdate(self, values, bindings)
    return self.connection:update(sql, bindings)
end

function Builder:updateOrInsert(attributes, values)
    if self:clone():where(attributes):exists() then
        if not values or next(values) == nil then return true end
        self:clone():where(attributes):limit(1):update(values)
        return true
    end
    return self:insert(Arr.merge(attributes, values or {}))
end

function Builder:increment(column, amount, extra)
    local values = Arr.copy(extra or {})
    values[column] = Expression.new(("%s + %s"):format(self.grammar:wrap(column), tonumber(amount or 1)))
    return self:update(values)
end

function Builder:decrement(column, amount, extra)
    local values = Arr.copy(extra or {})
    values[column] = Expression.new(("%s - %s"):format(self.grammar:wrap(column), tonumber(amount or 1)))
    return self:update(values)
end

function Builder:delete(id)
    if id ~= nil then self:where("id", "=", id) end
    local bindings = { n = 0 }
    return self.connection:delete(self.grammar:compileDelete(self, bindings), bindings)
end

function Builder:truncate()
    return self.connection:statement(self.grammar:compileTruncate(self))
end

return Builder
