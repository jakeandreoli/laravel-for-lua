--- Illuminate\Database\Schema\Blueprint

local class = require("Illuminate.Support.class")
local Arr = require("Illuminate.Support.Arr")
local Str = require("Illuminate.Support.Str")

-- Column definition ------------------------------------------------------------

local Column = class("ColumnDefinition")

function Column:__construct(blueprint, attributes)
    self.blueprint = blueprint
    for key, value in pairs(attributes) do self[key] = value end
end

function Column:nullable(value)
    self.isNullable = value ~= false
    return self
end

function Column:default(value)
    self.hasDefault, self.defaultValue = true, value
    return self
end

function Column:useCurrent()
    self.currentTimestamp = true
    return self
end

function Column:unsigned()
    self.isUnsigned = true
    return self
end

function Column:unique()
    self.blueprint:unique(self.name)
    return self
end

function Column:index()
    self.blueprint:index(self.name)
    return self
end

function Column:primary()
    self.isPrimary = true
    return self
end

--- foreignId("user_id"):constrained() → references users.id
function Column:constrained(table_, column)
    self.foreign = self.blueprint:foreign(self.name)
        :references(column or "id")
        :on(table_ or Str.plural((self.name:gsub("_id$", ""))))
    return self
end

function Column:references(column)
    self.foreign = self.blueprint:foreign(self.name):references(column)
    return self
end

function Column:on(table_)
    self.foreign:on(table_)
    return self
end

function Column:onDelete(action)
    self.foreign:onDelete(action)
    return self
end

function Column:onUpdate(action)
    self.foreign:onUpdate(action)
    return self
end

function Column:cascadeOnDelete() return self:onDelete("cascade") end
function Column:nullOnDelete() return self:onDelete("set null") end
function Column:restrictOnDelete() return self:onDelete("restrict") end
function Column:cascadeOnUpdate() return self:onUpdate("cascade") end

-- Foreign key definition ---------------------------------------------------------

local Foreign = class("ForeignKeyDefinition")

function Foreign:__construct(columns) self.columns = columns end

function Foreign:references(column)
    self.referenced = Arr.wrap(column)
    return self
end

function Foreign:on(table_)
    self.table = table_
    return self
end

function Foreign:onDelete(action)
    self.deleteAction = action
    return self
end

function Foreign:onUpdate(action)
    self.updateAction = action
    return self
end

function Foreign:cascadeOnDelete() return self:onDelete("cascade") end
function Foreign:nullOnDelete() return self:onDelete("set null") end

-- Blueprint ----------------------------------------------------------------------

local Blueprint = class("Blueprint")

function Blueprint:__construct(table_)
    self.table = table_
    self.columns = {}
    self.indexes = {}
    self.foreigns = {}
    self.commands = {}
end

function Blueprint:addColumn(kind, name, attributes)
    attributes = attributes or {}
    attributes.type, attributes.name = kind, name
    local column = Column.new(self, attributes)
    self.columns[#self.columns + 1] = column
    return column
end

function Blueprint:id(name) return self:addColumn("bigInteger", name or "id", { autoIncrement = true }) end
function Blueprint:increments(name) return self:addColumn("integer", name, { autoIncrement = true }) end
function Blueprint:bigIncrements(name) return self:addColumn("bigInteger", name, { autoIncrement = true }) end
function Blueprint:string(name, length) return self:addColumn("string", name, { length = length or 255 }) end
function Blueprint:char(name, length) return self:addColumn("char", name, { length = length or 255 }) end
function Blueprint:text(name) return self:addColumn("text", name) end
function Blueprint:mediumText(name) return self:addColumn("mediumText", name) end
function Blueprint:longText(name) return self:addColumn("longText", name) end
function Blueprint:integer(name) return self:addColumn("integer", name) end
function Blueprint:tinyInteger(name) return self:addColumn("tinyInteger", name) end
function Blueprint:smallInteger(name) return self:addColumn("smallInteger", name) end
function Blueprint:bigInteger(name) return self:addColumn("bigInteger", name) end
function Blueprint:unsignedInteger(name) return self:addColumn("integer", name, { isUnsigned = true }) end
function Blueprint:unsignedBigInteger(name) return self:addColumn("bigInteger", name, { isUnsigned = true }) end
function Blueprint:foreignId(name) return self:unsignedBigInteger(name) end
function Blueprint:float(name) return self:addColumn("float", name) end
function Blueprint:double(name) return self:addColumn("double", name) end
function Blueprint:boolean(name) return self:addColumn("boolean", name) end
function Blueprint:date(name) return self:addColumn("date", name) end
function Blueprint:time(name) return self:addColumn("time", name) end
function Blueprint:dateTime(name) return self:addColumn("dateTime", name) end
function Blueprint:timestamp(name) return self:addColumn("timestamp", name) end
function Blueprint:json(name) return self:addColumn("json", name) end
function Blueprint:jsonb(name) return self:addColumn("json", name) end
function Blueprint:uuid(name) return self:addColumn("uuid", name or "uuid") end
function Blueprint:binary(name) return self:addColumn("binary", name) end

function Blueprint:decimal(name, total, places)
    return self:addColumn("decimal", name, { total = total or 8, places = places or 2 })
end

function Blueprint:enum(name, allowed)
    return self:addColumn("enum", name, { allowed = allowed })
end

function Blueprint:timestamps()
    self:timestamp("created_at"):nullable()
    self:timestamp("updated_at"):nullable()
end

function Blueprint:softDeletes(name)
    return self:timestamp(name or "deleted_at"):nullable()
end

function Blueprint:rememberToken()
    return self:string("remember_token", 100):nullable()
end

function Blueprint:morphs(name)
    self:string(name .. "_type")
    self:unsignedBigInteger(name .. "_id")
    self:index({ name .. "_type", name .. "_id" })
end

local function indexName(self, kind, columns, name)
    return name or (self.table .. "_" .. table.concat(columns, "_") .. "_" .. kind):gsub("[%.%-]", "_")
end

function Blueprint:unique(columns, name)
    columns = Arr.wrap(columns)
    self.indexes[#self.indexes + 1] = { type = "unique", columns = columns, name = indexName(self, "unique", columns, name) }
    return self
end

function Blueprint:index(columns, name)
    columns = Arr.wrap(columns)
    self.indexes[#self.indexes + 1] = { type = "index", columns = columns, name = indexName(self, "index", columns, name) }
    return self
end

function Blueprint:primary(columns)
    self.primaryKey = Arr.wrap(columns)
    return self
end

function Blueprint:foreign(columns)
    local foreign = Foreign.new(Arr.wrap(columns))
    self.foreigns[#self.foreigns + 1] = foreign
    return foreign
end

function Blueprint:dropColumn(...)
    for _, column in ipairs(Arr.flatten({ ... })) do
        self.commands[#self.commands + 1] = { type = "dropColumn", column = column }
    end
end

function Blueprint:renameColumn(from, to)
    self.commands[#self.commands + 1] = { type = "renameColumn", from = from, to = to }
end

function Blueprint:dropIndex(name)
    self.commands[#self.commands + 1] = { type = "dropIndex", name = name }
end

Blueprint.dropUnique = Blueprint.dropIndex

function Blueprint:dropTimestamps() self:dropColumn("created_at", "updated_at") end
function Blueprint:dropSoftDeletes() self:dropColumn("deleted_at") end

return Blueprint
