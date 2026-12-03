--- Illuminate\Database\Eloquent\Builder

local Arr = require("Illuminate.Support.Arr")
local Str = require("Illuminate.Support.Str")
local Collection = require("Illuminate.Support.Collection")
local HttpException = require("Illuminate.Http.HttpException")

local Builder = {}
Builder.__name = "EloquentBuilder"

local function now() return os.date("!%Y-%m-%d %H:%M:%S") end

-- Anything not defined here falls through to model scopes, then to the
-- underlying query builder.
Builder.__index = function(self, key)
    local own = Builder[key]
    if own ~= nil then return own end

    local model = rawget(self, "model")
    if type(key) == "string" then
        local scope = model["scope" .. Str.studly(key)]
        if scope then
            return function(builder, ...)
                return scope(builder, ...) or builder
            end
        end
    end

    local query = rawget(self, "query")
    local method = query[key]
    if type(method) == "function" then
        return function(builder, ...)
            local result = method(query, ...)
            if result == query then return builder end
            return result
        end
    end
    return method
end

function Builder.new(model)
    local self = setmetatable({}, Builder)
    self.model = model
    self.query = model.getConnection():table(model.getTable())
    self.eagerLoad = {}

    if model.softDeletes then
        self.query:whereNull(model.getTable() .. "." .. model.deletedAtColumn)
        self.query.wheres[#self.query.wheres].softDeleteScope = true
    end
    return self
end

function Builder:getModel() return self.model end
function Builder:getQuery() return self.query end
function Builder:toSql() return self.query:toSql() end

function Builder:clone()
    local copy = setmetatable({}, Builder)
    copy.model, copy.query, copy.eagerLoad = self.model, self.query:clone(), Arr.copy(self.eagerLoad)
    return copy
end

function Builder:when(condition, callback, default)
    if condition then return callback(self, condition) or self end
    if default then return default(self, condition) or self end
    return self
end

function Builder:tap(callback)
    callback(self)
    return self
end

-- Soft deletes ------------------------------------------------------------------

function Builder:withTrashed()
    local wheres = {}
    for _, where in ipairs(self.query.wheres) do
        if not where.softDeleteScope then wheres[#wheres + 1] = where end
    end
    if wheres[1] then wheres[1].boolean = "and" end
    self.query.wheres = wheres
    return self
end

function Builder:onlyTrashed()
    self:withTrashed()
    self.query:whereNotNull(self.model.getTable() .. "." .. self.model.deletedAtColumn)
    return self
end

-- Eager loading -------------------------------------------------------------------

function Builder:with(...)
    for _, name in ipairs(Arr.flatten({ ... })) do
        local head, rest = name:match("^([^%.]+)%.(.+)$")
        head = head or name
        self.eagerLoad[head] = self.eagerLoad[head] or {}
        if rest then table.insert(self.eagerLoad[head], rest) end
    end
    return self
end

function Builder:eagerLoadRelations(models)
    if #models == 0 then return end
    local Relations = require("Illuminate.Database.Eloquent.Relations")
    for _, name in ipairs(Arr.keys(self.eagerLoad)) do
        local definition = self.model.relations and self.model.relations[name]
        if not definition then
            error(("Call to undefined relationship [%s] on model [%s]."):format(name, self.model.__name), 0)
        end
        local relation = Relations.noConstraints(function() return definition(models[1]) end)
        relation:addEagerConstraints(models)
        if #self.eagerLoad[name] > 0 then relation.query:with(self.eagerLoad[name]) end
        relation:match(models, relation:getEager():all(), name)
    end
end

-- Retrieval -----------------------------------------------------------------------

function Builder:hydrate(rows)
    local models = {}
    for i, row in ipairs(rows) do models[i] = self.model.newFromBuilder(row) end
    return models
end

function Builder:get(columns)
    local models = self:hydrate(self.query:getRows(columns))
    self:eagerLoadRelations(models)
    return Collection.new(models)
end

function Builder:first(columns)
    local limit = self.query.limitValue
    self.query.limitValue = 1
    local result = self:get(columns):first()
    self.query.limitValue = limit
    return result
end

function Builder:firstOrFail(columns)
    local model = self:first(columns)
    if not model then
        error(HttpException.new(404, ("No query results for model [%s]."):format(self.model.__name)), 0)
    end
    return model
end

function Builder:find(id, columns)
    if type(id) == "table" then return self:findMany(id, columns) end
    self.query:where(self.model.getTable() .. "." .. self.model.primaryKey, "=", id)
    return self:first(columns)
end

function Builder:findMany(ids, columns)
    self.query:whereIn(self.model.getTable() .. "." .. self.model.primaryKey, ids)
    return self:get(columns)
end

function Builder:findOrFail(id, columns)
    local model = self:find(id, columns)
    if not model then
        error(HttpException.new(404, ("No query results for model [%s] %s"):format(
            self.model.__name, tostring(id))), 0)
    end
    return model
end

function Builder:firstWhere(column, operator, value)
    self.query:where(column, operator, value)
    return self:first()
end

function Builder:all() return self:get() end

function Builder:paginate(perPage, page)
    local result = self.query:paginate(perPage or self.model.perPage, page)
    local models = self:hydrate(result.data:all())
    self:eagerLoadRelations(models)
    result.data = Collection.new(models)
    return result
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

function Builder:each(callback, count)
    return self:chunk(count or 1000, function(models)
        for _, model in ipairs(models:all()) do
            if callback(model) == false then return false end
        end
    end)
end

-- Creation ------------------------------------------------------------------------

function Builder:make(attributes) return self.model.new(attributes) end

function Builder:create(attributes)
    local model = self.model.new(attributes)
    model:save()
    return model
end

function Builder:forceCreate(attributes)
    local model = self.model.new()
    model:forceFill(attributes or {})
    model:save()
    return model
end

function Builder:firstOrNew(attributes, values)
    local existing = self:clone():where(attributes):first()
    if existing then return existing end
    return self.model.new(Arr.merge(attributes, values or {}))
end

function Builder:firstOrCreate(attributes, values)
    local model = self:firstOrNew(attributes, values)
    if not model.exists then model:save() end
    return model
end

function Builder:updateOrCreate(attributes, values)
    local model = self:firstOrNew(attributes)
    model:fill(values or {})
    model:save()
    return model
end

-- Bulk writes ---------------------------------------------------------------------

function Builder:update(values)
    values = Arr.copy(values)
    if self.model.timestamps and values[self.model.updatedAtColumn] == nil then
        values[self.model.updatedAtColumn] = now()
    end
    return self.query:update(values)
end

function Builder:delete()
    if self.model.softDeletes then
        return self.query:update({ [self.model.deletedAtColumn] = now() })
    end
    return self.query:delete()
end

function Builder:forceDelete() return self.query:delete() end

function Builder:restore()
    self:withTrashed()
    return self.query:update({ [self.model.deletedAtColumn] = self.model.getConnection():raw("NULL") })
end

return Builder
