--- Illuminate\Database\Eloquent\Model
--
--   local User = Model.extend("User", {
--       fillable = { "name", "email" },
--       casts = { is_admin = "boolean" },
--       relations = {
--           posts = function(user) return user:hasMany(require("App.Models.Post")) end,
--       },
--   })
--
--   local user = User.create({ name = "Taylor", email = "taylor@example.com" })
--   user.name = "Not Taylor"
--   user:save()
--   user.posts            --> Collection (lazy loaded)
--   user:relation("posts"):where("published", true):get()
--
-- Lua has a single namespace for fields and methods, so relationships are
-- declared in a `relations` table instead of as methods: `user.posts` gives
-- you the results and `user:relation("posts")` gives you the query.

local Arr = require("Illuminate.Support.Arr")
local Str = require("Illuminate.Support.Str")
local Json = require("Illuminate.Support.Json")
local Collection = require("Illuminate.Support.Collection")
local EloquentBuilder = require("Illuminate.Database.Eloquent.Builder")
local Relations = require("Illuminate.Database.Eloquent.Relations")

local internal = {
    _attributes = true, _original = true, _relations = true,
    exists = true, wasRecentlyCreated = true,
}

local NULL_RELATION = {}
local resolver
local unguarded = false

local function now() return os.date("!%Y-%m-%d %H:%M:%S") end

-- Static methods forwarded to a fresh query builder: User.where(...), User.find(1)
local forwarded = {
    "all", "find", "findOrFail", "findMany", "first", "firstOrFail", "firstWhere", "get",
    "where", "orWhere", "whereIn", "whereNotIn", "whereNull", "whereNotNull", "whereBetween",
    "whereLike", "orderBy", "orderByDesc", "latest", "oldest", "limit", "take", "select",
    "create", "forceCreate", "firstOrCreate", "firstOrNew", "updateOrCreate", "with",
    "count", "exists", "pluck", "max", "min", "sum", "avg", "paginate", "chunk",
    "withTrashed", "onlyTrashed", "inRandomOrder", "when",
}

local events = {
    "retrieved", "creating", "created", "updating", "updated", "saving", "saved",
    "deleting", "deleted", "restoring", "restored",
}

local makeClass

local Model = {}

-- Instance behaviour --------------------------------------------------------------

function Model:getAttributes() return self._attributes end
function Model:getOriginal(key) if key then return self._original[key] end return self._original end
function Model:getKeyName() return self.primaryKey end
function Model:getKey() return self._attributes[self.primaryKey] end
function Model:getRouteKey() return self:getKey() end

local function castGet(kind, value)
    if value == nil then return nil end
    if kind == "integer" or kind == "int" then return math.tointeger(tonumber(value)) or tonumber(value) end
    if kind == "float" or kind == "double" or kind == "decimal" then return tonumber(value) end
    if kind == "boolean" or kind == "bool" then
        return value == true or value == 1 or value == "1" or value == "true"
    end
    if kind == "string" then return tostring(value) end
    if kind == "json" or kind == "array" or kind == "object" or kind == "collection" then
        if type(value) == "string" then
            local ok, decoded = pcall(Json.decode, value)
            value = ok and decoded or nil
        end
        if kind == "collection" and value then return Collection.new(value) end
        return value
    end
    return value
end

local function castSet(kind, value)
    if value == nil then return nil end
    if kind == "boolean" or kind == "bool" then
        return (value == true or value == 1 or value == "1" or value == "true") and 1 or 0
    end
    if kind == "json" or kind == "array" or kind == "object" or kind == "collection" then
        if type(value) == "table" then return Json.encode(value) end
    end
    if kind == "integer" or kind == "int" then return math.tointeger(tonumber(value)) or tonumber(value) end
    return value
end

function Model:getAttribute(key)
    if type(key) ~= "string" then return nil end
    local cls = self.class
    local value = self._attributes[key]

    -- Accessor lookups are cached per class: resolving the studly method
    -- name on every attribute read is most of the cost of serializing a model.
    local accessors = rawget(cls, "_accessors")
    local accessor = accessors[key]
    if accessor == nil then
        accessor = cls["get" .. Str.studly(key) .. "Attribute"] or false
        accessors[key] = accessor
    end
    if accessor then return accessor(self, value) end

    if value ~= nil then
        local kind = cls.casts[key]
        if kind then return castGet(kind, value) end
        return value
    end

    local loaded = self._relations[key]
    if loaded ~= nil then
        if loaded == NULL_RELATION then return nil end
        return loaded
    end

    if cls.relations[key] then
        local results = self:relation(key):getResults()
        self:setRelation(key, results)
        return results
    end
    return nil
end

function Model:setAttribute(key, value)
    local cls = self.class
    local mutators = rawget(cls, "_mutators")
    local mutator = mutators[key]
    if mutator == nil then
        mutator = cls["set" .. Str.studly(key) .. "Attribute"] or false
        mutators[key] = mutator
    end
    if mutator then
        mutator(self, value)
        return self
    end
    local kind = cls.casts[key]
    if kind then value = castSet(kind, value) end
    self._attributes[key] = value
    return self
end

function Model:isFillable(key)
    if unguarded then return true end
    local cls = self.class
    if #cls.fillable > 0 then return Arr.contains(cls.fillable, key) end
    if Arr.contains(cls.guarded, "*") then return false end
    return not Arr.contains(cls.guarded, key)
end

function Model:fill(attributes)
    local cls = self.class
    local totallyGuarded = #cls.fillable == 0 and Arr.contains(cls.guarded, "*") and not unguarded
    for _, key in ipairs(Arr.keys(attributes or {})) do
        if self:isFillable(key) then
            self:setAttribute(key, attributes[key])
        elseif totallyGuarded then
            error(("Add [%s] to fillable property to allow mass assignment on [%s]."):format(key, cls.__name), 0)
        end
    end
    return self
end

function Model:forceFill(attributes)
    for key, value in pairs(attributes) do self:setAttribute(key, value) end
    return self
end

function Model:syncOriginal()
    self._original = Arr.copy(self._attributes)
    return self
end

function Model:getDirty()
    local dirty, count = {}, 0
    for key, value in pairs(self._attributes) do
        if self._original[key] ~= value then
            dirty[key] = value
            count = count + 1
        end
    end
    for key in pairs(self._original) do
        if self._attributes[key] == nil then
            dirty[key] = Json.null
            count = count + 1
        end
    end
    return dirty, count
end

function Model:isDirty(key)
    local dirty, count = self:getDirty()
    if key then return dirty[key] ~= nil end
    return count > 0
end

function Model:isClean(key) return not self:isDirty(key) end

function Model:fireModelEvent(event)
    local cls = self.class
    while cls do
        local listeners = rawget(cls, "_listeners")
        for _, listener in ipairs(listeners and listeners[event] or {}) do
            if listener(self) == false then return false end
        end
        cls = cls.super
    end
    return true
end

function Model:newQuery() return EloquentBuilder.new(self.class) end

local function keyQuery(self)
    local cls = self.class
    return cls.getConnection():table(cls.getTable()):where(cls.primaryKey, "=", self._original[cls.primaryKey] or self:getKey())
end

function Model:save()
    local cls = self.class
    if self:fireModelEvent("saving") == false then return false end

    if self.exists then
        local _, count = self:getDirty()
        if count > 0 then
            if self:fireModelEvent("updating") == false then return false end
            if cls.timestamps and self._attributes[cls.updatedAtColumn] == self._original[cls.updatedAtColumn] then
                self._attributes[cls.updatedAtColumn] = now()
            end
            local values = {}
            for key, value in pairs((self:getDirty())) do
                values[key] = value == Json.null and cls.getConnection():raw("NULL") or value
            end
            keyQuery(self):update(values)
            self:syncOriginal()
            self:fireModelEvent("updated")
        end
    else
        if self:fireModelEvent("creating") == false then return false end
        if cls.timestamps then
            local time = now()
            if self._attributes[cls.createdAtColumn] == nil then self._attributes[cls.createdAtColumn] = time end
            if self._attributes[cls.updatedAtColumn] == nil then self._attributes[cls.updatedAtColumn] = time end
        end
        local query = cls.getConnection():table(cls.getTable())
        if cls.incrementing and self._attributes[cls.primaryKey] == nil then
            self._attributes[cls.primaryKey] = query:insertGetId(self._attributes)
        else
            query:insert(self._attributes)
        end
        self.exists = true
        self.wasRecentlyCreated = true
        self:syncOriginal()
        self:fireModelEvent("created")
    end

    self:fireModelEvent("saved")
    return true
end

function Model:update(attributes)
    if not self.exists then return false end
    return self:fill(attributes):save()
end

function Model:trashed()
    return self.class.softDeletes and self._attributes[self.class.deletedAtColumn] ~= nil
end

function Model:delete()
    local cls = self.class
    if not self.exists then return false end
    if self:fireModelEvent("deleting") == false then return false end
    if cls.softDeletes then
        local time = now()
        keyQuery(self):update({ [cls.deletedAtColumn] = time })
        self._attributes[cls.deletedAtColumn] = time
        self:syncOriginal()
    else
        keyQuery(self):delete()
        self.exists = false
    end
    self:fireModelEvent("deleted")
    return true
end

function Model:forceDelete()
    if not self.exists then return false end
    if self:fireModelEvent("deleting") == false then return false end
    keyQuery(self):delete()
    self.exists = false
    self:fireModelEvent("deleted")
    return true
end

function Model:restore()
    local cls = self.class
    if self:fireModelEvent("restoring") == false then return false end
    self._attributes[cls.deletedAtColumn] = nil
    local saved = self:save()
    self:fireModelEvent("restored")
    return saved
end

function Model:fresh()
    if not self.exists then return nil end
    return self.class.query():withTrashed():find(self:getKey())
end

function Model:refresh()
    local fresh = self:fresh()
    if fresh then
        self._attributes = fresh._attributes
        self._relations = {}
        self:syncOriginal()
    end
    return self
end

function Model:replicate()
    local attributes = Arr.except(self._attributes, {
        self.class.primaryKey, self.class.createdAtColumn, self.class.updatedAtColumn,
    })
    local copy = self.class.new()
    copy._attributes = attributes
    return copy
end

function Model:increment(column, amount)
    amount = amount or 1
    keyQuery(self):increment(column, amount)
    self._attributes[column] = (tonumber(self._attributes[column]) or 0) + amount
    self._original[column] = self._attributes[column]
    return self
end

function Model:decrement(column, amount) return self:increment(column, -(amount or 1)) end

function Model:touch()
    self._attributes[self.class.updatedAtColumn] = now()
    return self:save()
end

function Model:is(other)
    return other ~= nil and type(other) == "table" and other.class == self.class
        and other:getKey() == self:getKey()
end

function Model:only(...)
    local out = {}
    for _, key in ipairs(Arr.flatten({ ... })) do out[key] = self:getAttribute(key) end
    return out
end

-- Relationships ---------------------------------------------------------------------

function Model:relation(name)
    local definition = self.class.relations[name]
    if not definition then
        error(("Call to undefined relationship [%s] on model [%s]."):format(name, self.class.__name), 0)
    end
    return definition(self)
end

function Model:setRelation(name, value)
    self._relations[name] = value == nil and NULL_RELATION or value
    return self
end

function Model:getRelation(name)
    local value = self._relations[name]
    if value == NULL_RELATION then return nil end
    return value
end

function Model:relationLoaded(name) return self._relations[name] ~= nil end

function Model:load(...)
    local builder = self.class.query():with(...)
    builder:eagerLoadRelations({ self })
    return self
end

local function foreignKeyFor(cls)
    return Str.snake(cls.__name) .. "_" .. cls.primaryKey
end

function Model:hasMany(related, foreignKey, localKey)
    return Relations.HasMany.new(related, self, foreignKey or foreignKeyFor(self.class),
        localKey or self.class.primaryKey, false)
end

function Model:hasOne(related, foreignKey, localKey)
    return Relations.HasMany.new(related, self, foreignKey or foreignKeyFor(self.class),
        localKey or self.class.primaryKey, true)
end

function Model:belongsTo(related, foreignKey, ownerKey)
    return Relations.BelongsTo.new(related, self, foreignKey or foreignKeyFor(related),
        ownerKey or related.primaryKey)
end

function Model:belongsToMany(related, pivotTable, foreignPivotKey, relatedPivotKey)
    if not pivotTable then
        local names = { Str.snake(self.class.__name), Str.snake(related.__name) }
        table.sort(names)
        pivotTable = table.concat(names, "_")
    end
    return Relations.BelongsToMany.new(related, self, pivotTable,
        foreignPivotKey or foreignKeyFor(self.class), relatedPivotKey or foreignKeyFor(related))
end

-- Serialization ---------------------------------------------------------------------

function Model:toArray()
    local cls = self.class
    local out = {}
    local function visible(key)
        if #cls.visible > 0 then return Arr.contains(cls.visible, key) end
        return not Arr.contains(cls.hidden, key)
    end
    for key in pairs(self._attributes) do
        if visible(key) then out[key] = self:getAttribute(key) end
    end
    for _, key in ipairs(cls.appends) do
        if visible(key) then out[key] = self:getAttribute(key) end
    end
    for key, value in pairs(self._relations) do
        if visible(key) and value ~= NULL_RELATION then
            if type(value) == "table" and type(value.toArray) == "function" then
                out[key] = value:toArray()
            else
                out[key] = value
            end
        end
    end
    return out
end

function Model:toJson(pretty) return Json.encode(self:toArray(), pretty) end

-- Class construction ------------------------------------------------------------------

local defaults = {
    primaryKey = "id", incrementing = true, timestamps = true, softDeletes = false,
    createdAtColumn = "created_at", updatedAtColumn = "updated_at", deletedAtColumn = "deleted_at",
    perPage = 15,
}
local tableDefaults = { "fillable", "guarded", "hidden", "visible", "casts", "appends", "relations" }

function makeClass(name, parent, definition)
    local cls = {}
    cls.__name = name
    cls.class = cls
    cls.super = parent
    cls._listeners = {}
    cls._accessors = {}
    cls._mutators = {}

    for key, value in pairs(definition or {}) do cls[key] = value end

    setmetatable(cls, {
        __index = function(_, key)
            if parent then
                local value = parent[key]
                if value ~= nil then return value end
            end
            return nil
        end,
        __call = function(_, ...) return cls.new(...) end,
        __tostring = function() return "class " .. name end,
    })

    local instanceMeta = {
        __name = name,
        __index = function(self, key)
            local value = cls[key]
            if value ~= nil then return value end
            return Model.getAttribute(self, key)
        end,
        __newindex = function(self, key, value)
            if internal[key] then
                rawset(self, key, value)
            else
                Model.setAttribute(self, key, value)
            end
        end,
        __tostring = function(self) return self:toJson() end,
    }

    function cls.new(attributes)
        local instance = {
            _attributes = {}, _original = {}, _relations = {},
            exists = false, wasRecentlyCreated = false,
        }
        setmetatable(instance, instanceMeta)
        if attributes then instance:fill(attributes) end
        return instance
    end

    function cls.newFromBuilder(row)
        local instance = cls.new()
        instance._attributes = row
        instance.exists = true
        instance:syncOriginal()
        instance:fireModelEvent("retrieved")
        return instance
    end

    function cls.extend(childName, childDefinition)
        return makeClass(childName, cls, childDefinition)
    end

    function cls.getTable()
        return cls.table or Str.snake(Str.plural(name))
    end

    function cls.getConnection()
        if not resolver then
            error("No database connection resolver has been set on Eloquent models.", 0)
        end
        return resolver(cls.connection)
    end

    function cls.query() return EloquentBuilder.new(cls) end

    for _, method in ipairs(forwarded) do
        cls[method] = function(...)
            local builder = EloquentBuilder.new(cls)
            return builder[method](builder, ...)
        end
    end

    function cls.destroy(...)
        local count = 0
        for _, id in ipairs(Arr.flatten({ ... })) do
            local model = cls.find(id)
            if model and model:delete() then count = count + 1 end
        end
        return count
    end

    function cls.truncate()
        return cls.getConnection():table(cls.getTable()):truncate()
    end

    for _, event in ipairs(events) do
        cls[event] = function(callback)
            cls._listeners[event] = cls._listeners[event] or {}
            table.insert(cls._listeners[event], callback)
        end
    end

    --- Register an observer object with methods named after model events.
    function cls.observe(observer)
        for _, event in ipairs(events) do
            if type(observer[event]) == "function" then
                cls[event](function(model) return observer[event](observer, model) end)
            end
        end
    end

    return cls
end

local Base = makeClass("Model", nil, Model)

for key, value in pairs(defaults) do Base[key] = value end
for _, key in ipairs(tableDefaults) do Base[key] = {} end
Base.guarded = { "*" }

--- Model.setConnectionResolver(function(name) return db:connection(name) end)
function Base.setConnectionResolver(callback) resolver = callback end
function Base.getConnectionResolver() return resolver end

function Base.unguard(state) unguarded = state ~= false end
function Base.reguard() unguarded = false end

return Base
