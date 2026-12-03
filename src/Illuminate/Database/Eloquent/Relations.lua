--- Illuminate\Database\Eloquent\Relations\*
--
-- HasOne, HasMany, BelongsTo and BelongsToMany, in one file.

local class = require("Illuminate.Support.class")
local Arr = require("Illuminate.Support.Arr")
local Collection = require("Illuminate.Support.Collection")

local Relations = {}

local constraints = true

--- Build a relation without the parent's constraints (used for eager loads).
function Relations.noConstraints(callback)
    local previous = constraints
    constraints = false
    local ok, relation = pcall(callback)
    constraints = previous
    if not ok then error(relation, 0) end
    return relation
end

local function uniqueKeys(models, key)
    local seen, keys = {}, {}
    for _, model in ipairs(models) do
        local value = model:getAttribute(key)
        if value ~= nil and not seen[value] then
            seen[value] = true
            keys[#keys + 1] = value
        end
    end
    return keys
end

--- Relations forward unknown calls to their Eloquent builder.
local function relationClass(name)
    local cls = class(name)
    cls.__index = function(self, key)
        local own = cls[key]
        if own ~= nil then return own end
        local query = rawget(self, "query")
        local method = query[key]
        if type(method) == "function" then
            return function(relation, ...)
                local result = method(query, ...)
                if result == query then return relation end
                return result
            end
        end
        return method
    end
    return cls
end

-- HasMany / HasOne --------------------------------------------------------------

local HasMany = relationClass("HasMany")

function HasMany:__construct(related, parent, foreignKey, localKey, single)
    self.related, self.parent = related, parent
    self.foreignKey, self.localKey, self.single = foreignKey, localKey, single
    self.query = related.query()
    if constraints then
        self.query:where(related.getTable() .. "." .. foreignKey, "=", parent:getAttribute(localKey))
    end
end

function HasMany:getResults()
    if self.parent:getAttribute(self.localKey) == nil then
        return (not self.single) and Collection.new() or nil
    end
    if self.single then return self.query:first() end
    return self.query:get()
end

function HasMany:addEagerConstraints(models)
    self.query:whereIn(self.related.getTable() .. "." .. self.foreignKey, uniqueKeys(models, self.localKey))
end

function HasMany:getEager() return self.query:get() end

function HasMany:match(models, results, name)
    local dictionary = {}
    for _, result in ipairs(results) do
        local key = result:getAttribute(self.foreignKey)
        dictionary[key] = dictionary[key] or {}
        table.insert(dictionary[key], result)
    end
    for _, model in ipairs(models) do
        local matches = dictionary[model:getAttribute(self.localKey)] or {}
        if self.single then
            model:setRelation(name, matches[1])
        else
            model:setRelation(name, Collection.new(matches))
        end
    end
end

function HasMany:make(attributes)
    local model = self.related.new(attributes)
    model:setAttribute(self.foreignKey, self.parent:getAttribute(self.localKey))
    return model
end

function HasMany:create(attributes)
    local model = self:make(attributes)
    model:save()
    return model
end

function HasMany:createMany(records)
    local out = Collection.new()
    for _, attributes in ipairs(records) do out:push(self:create(attributes)) end
    return out
end

function HasMany:save(model)
    model:setAttribute(self.foreignKey, self.parent:getAttribute(self.localKey))
    model:save()
    return model
end

-- BelongsTo ---------------------------------------------------------------------

local BelongsTo = relationClass("BelongsTo")

function BelongsTo:__construct(related, child, foreignKey, ownerKey)
    self.related, self.child = related, child
    self.foreignKey, self.ownerKey = foreignKey, ownerKey
    self.query = related.query()
    if constraints then
        self.query:where(related.getTable() .. "." .. ownerKey, "=", child:getAttribute(foreignKey))
    end
end

function BelongsTo:getResults()
    if self.child:getAttribute(self.foreignKey) == nil then return nil end
    return self.query:first()
end

function BelongsTo:addEagerConstraints(models)
    self.query:whereIn(self.related.getTable() .. "." .. self.ownerKey, uniqueKeys(models, self.foreignKey))
end

function BelongsTo:getEager() return self.query:get() end

function BelongsTo:match(models, results, name)
    local dictionary = {}
    for _, result in ipairs(results) do dictionary[result:getAttribute(self.ownerKey)] = result end
    for _, model in ipairs(models) do
        local key = model:getAttribute(self.foreignKey)
        model:setRelation(name, key ~= nil and dictionary[key] or nil)
    end
end

function BelongsTo:associate(model)
    self.child:setAttribute(self.foreignKey, model:getAttribute(self.ownerKey))
    return self.child
end

function BelongsTo:dissociate()
    self.child:setAttribute(self.foreignKey, nil)
    return self.child
end

-- BelongsToMany -----------------------------------------------------------------

local BelongsToMany = relationClass("BelongsToMany")

function BelongsToMany:__construct(related, parent, pivotTable, foreignPivotKey, relatedPivotKey)
    self.related, self.parent, self.pivotTable = related, parent, pivotTable
    self.foreignPivotKey, self.relatedPivotKey = foreignPivotKey, relatedPivotKey
    self.pivotColumns = {}
    self.query = related.query()

    local relatedTable = related.getTable()
    self.query:join(pivotTable, relatedTable .. "." .. related.primaryKey, "=", pivotTable .. "." .. relatedPivotKey)
    if constraints then
        self.query:where(pivotTable .. "." .. foreignPivotKey, "=", parent:getKey())
    end
end

function BelongsToMany:withPivot(...)
    for _, column in ipairs(Arr.flatten({ ... })) do self.pivotColumns[#self.pivotColumns + 1] = column end
    return self
end

local function selectColumns(self)
    local columns = { self.related.getTable() .. ".*" }
    for _, column in ipairs(Arr.merge({ self.foreignPivotKey, self.relatedPivotKey }, self.pivotColumns)) do
        columns[#columns + 1] = ("%s.%s as pivot_%s"):format(self.pivotTable, column, column)
    end
    return columns
end

local function extractPivot(models)
    for _, model in ipairs(models) do
        local pivot = {}
        for key, value in pairs(model:getAttributes()) do
            local column = key:match("^pivot_(.+)$")
            if column then pivot[column] = value end
        end
        for column in pairs(pivot) do
            model._attributes["pivot_" .. column] = nil
            model._original["pivot_" .. column] = nil
        end
        model:setRelation("pivot", pivot)
    end
    return models
end

function BelongsToMany:get()
    return Collection.new(extractPivot(self.query:get(selectColumns(self)):all()))
end

function BelongsToMany:first()
    return self:limit(1):get():first()
end

function BelongsToMany:getResults()
    if self.parent:getKey() == nil then return Collection.new() end
    return self:get()
end

function BelongsToMany:addEagerConstraints(models)
    self.query:whereIn(self.pivotTable .. "." .. self.foreignPivotKey, uniqueKeys(models, self.parent.primaryKey))
end

function BelongsToMany:getEager() return self:get() end

function BelongsToMany:match(models, results, name)
    local dictionary = {}
    for _, result in ipairs(results) do
        local key = result:getRelation("pivot")[self.foreignPivotKey]
        dictionary[key] = dictionary[key] or {}
        table.insert(dictionary[key], result)
    end
    for _, model in ipairs(models) do
        model:setRelation(name, Collection.new(dictionary[model:getKey()] or {}))
    end
end

local function pivotQuery(self)
    return self.parent.getConnection():table(self.pivotTable)
        :where(self.foreignPivotKey, "=", self.parent:getKey())
end

local function normalizeIds(ids)
    if type(ids) == "table" and type(ids.getKey) == "function" then return { ids:getKey() } end
    if type(ids) == "table" and ids.class == Collection then
        return ids:map(function(model) return model:getKey() end):all()
    end
    return Arr.wrap(ids)
end

function BelongsToMany:attach(ids, attributes)
    local rows = {}
    for _, id in ipairs(normalizeIds(ids)) do
        local row = Arr.copy(attributes or {})
        row[self.foreignPivotKey], row[self.relatedPivotKey] = self.parent:getKey(), id
        rows[#rows + 1] = row
    end
    if #rows > 0 then self.parent.getConnection():table(self.pivotTable):insert(rows) end
end

function BelongsToMany:detach(ids)
    local query = pivotQuery(self)
    if ids ~= nil then query:whereIn(self.relatedPivotKey, normalizeIds(ids)) end
    return query:delete()
end

function BelongsToMany:sync(ids)
    ids = normalizeIds(ids)
    local current = pivotQuery(self):pluck(self.relatedPivotKey):all()
    local changes = { attached = {}, detached = {} }
    for _, id in ipairs(current) do
        if not Arr.contains(ids, id) then changes.detached[#changes.detached + 1] = id end
    end
    for _, id in ipairs(ids) do
        if not Arr.contains(current, id) then changes.attached[#changes.attached + 1] = id end
    end
    if #changes.detached > 0 then self:detach(changes.detached) end
    if #changes.attached > 0 then self:attach(changes.attached) end
    return changes
end

function BelongsToMany:toggle(ids)
    local current = pivotQuery(self):pluck(self.relatedPivotKey):all()
    for _, id in ipairs(normalizeIds(ids)) do
        if Arr.contains(current, id) then self:detach(id) else self:attach(id) end
    end
end

Relations.HasMany = HasMany
Relations.BelongsTo = BelongsTo
Relations.BelongsToMany = BelongsToMany

return Relations
