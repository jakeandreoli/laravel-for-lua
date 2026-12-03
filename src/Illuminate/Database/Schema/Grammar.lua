--- Illuminate\Database\Schema\Grammars\Grammar (SQLite, MySQL, PostgreSQL)

local class = require("Illuminate.Support.class")
local QueryGrammar = require("Illuminate.Database.Query.Grammar")
local Expression = require("Illuminate.Database.Expression")

local Grammar = class("SchemaGrammar")

local types = {
    sqlite = {
        string = "varchar", char = "varchar", text = "text", mediumText = "text", longText = "text",
        integer = "integer", tinyInteger = "integer", smallInteger = "integer", bigInteger = "integer",
        float = "float", double = "double", decimal = "numeric", boolean = "tinyint(1)",
        date = "date", time = "time", dateTime = "datetime", timestamp = "datetime",
        json = "text", uuid = "varchar", binary = "blob", enum = "varchar",
    },
    mysql = {
        string = "varchar(%d)", char = "char(%d)", text = "text", mediumText = "mediumtext", longText = "longtext",
        integer = "int", tinyInteger = "tinyint", smallInteger = "smallint", bigInteger = "bigint",
        float = "float", double = "double", decimal = "decimal(%d, %d)", boolean = "tinyint(1)",
        date = "date", time = "time", dateTime = "datetime", timestamp = "timestamp",
        json = "json", uuid = "char(36)", binary = "blob", enum = "enum",
    },
    pgsql = {
        string = "varchar(%d)", char = "char(%d)", text = "text", mediumText = "text", longText = "text",
        integer = "integer", tinyInteger = "smallint", smallInteger = "smallint", bigInteger = "bigint",
        float = "real", double = "double precision", decimal = "decimal(%d, %d)", boolean = "boolean",
        date = "date", time = "time(0)", dateTime = "timestamp(0)", timestamp = "timestamp(0)",
        json = "jsonb", uuid = "uuid", binary = "bytea", enum = "varchar(255)",
    },
}

function Grammar:__construct(driver)
    self.driver = driver or "sqlite"
    self.query = QueryGrammar.new(self.driver)
end

function Grammar:wrap(value) return self.query:wrap(value) end

function Grammar:quote(value)
    if Expression.is(value) then return value:getValue() end
    if type(value) == "boolean" then
        if self.driver == "pgsql" then return value and "true" or "false" end
        return value and "1" or "0"
    end
    if type(value) == "number" then return tostring(value) end
    return "'" .. tostring(value):gsub("'", "''") .. "'"
end

function Grammar:columnType(column)
    local template = types[self.driver][column.type]
        or error(("Column type [%s] is not supported."):format(tostring(column.type)), 0)

    if column.autoIncrement then
        if self.driver == "sqlite" then return "integer primary key autoincrement" end
        if self.driver == "pgsql" then
            return (column.type == "bigInteger" and "bigserial" or "serial") .. " primary key"
        end
        return template .. " unsigned auto_increment primary key"
    end

    local sql = template
    if column.type == "decimal" then
        sql = template:format(column.total, column.places)
    elseif column.type == "string" or column.type == "char" then
        sql = template:format(column.length)
    elseif column.type == "enum" and self.driver == "mysql" then
        local allowed = {}
        for i, value in ipairs(column.allowed) do allowed[i] = self:quote(value) end
        sql = "enum(" .. table.concat(allowed, ", ") .. ")"
    end
    if column.isUnsigned and self.driver == "mysql" then sql = sql .. " unsigned" end
    return sql
end

function Grammar:compileColumn(column)
    local sql = self:wrap(column.name) .. " " .. self:columnType(column)
    if column.autoIncrement then return sql end

    sql = sql .. (column.isNullable and " null" or " not null")
    if column.hasDefault then
        sql = sql .. " default " .. self:quote(column.defaultValue)
    elseif column.currentTimestamp then
        sql = sql .. " default CURRENT_TIMESTAMP"
    end
    if column.isPrimary then sql = sql .. " primary key" end
    if column.type == "enum" and self.driver ~= "mysql" then
        local allowed = {}
        for i, value in ipairs(column.allowed) do allowed[i] = self:quote(value) end
        sql = sql .. (" check (%s in (%s))"):format(self:wrap(column.name), table.concat(allowed, ", "))
    end
    return sql
end

function Grammar:compileForeign(foreign)
    local sql = ("foreign key (%s) references %s (%s)"):format(
        self.query:columnize(foreign.columns), self:wrap(foreign.table), self.query:columnize(foreign.referenced))
    if foreign.deleteAction then sql = sql .. " on delete " .. foreign.deleteAction end
    if foreign.updateAction then sql = sql .. " on update " .. foreign.updateAction end
    return sql
end

function Grammar:compileIndex(blueprint, index)
    return ("create %sindex %s on %s (%s)"):format(index.type == "unique" and "unique " or "",
        self:wrap(index.name), self:wrap(blueprint.table), self.query:columnize(index.columns))
end

--- Returns a list of SQL statements.
function Grammar:compileCreate(blueprint, ifNotExists)
    local definitions = {}
    for _, column in ipairs(blueprint.columns) do
        definitions[#definitions + 1] = self:compileColumn(column)
    end
    if blueprint.primaryKey then
        definitions[#definitions + 1] = "primary key (" .. self.query:columnize(blueprint.primaryKey) .. ")"
    end
    for _, foreign in ipairs(blueprint.foreigns) do
        definitions[#definitions + 1] = self:compileForeign(foreign)
    end

    local statements = {
        ("create table %s%s (%s)"):format(ifNotExists and "if not exists " or "",
            self:wrap(blueprint.table), table.concat(definitions, ", ")),
    }
    for _, index in ipairs(blueprint.indexes) do
        statements[#statements + 1] = self:compileIndex(blueprint, index)
    end
    return statements
end

function Grammar:compileAlter(blueprint)
    local statements, table_ = {}, self:wrap(blueprint.table)
    for _, column in ipairs(blueprint.columns) do
        statements[#statements + 1] = ("alter table %s add column %s"):format(table_, self:compileColumn(column))
    end
    for _, command in ipairs(blueprint.commands) do
        if command.type == "dropColumn" then
            statements[#statements + 1] = ("alter table %s drop column %s"):format(table_, self:wrap(command.column))
        elseif command.type == "renameColumn" then
            statements[#statements + 1] = ("alter table %s rename column %s to %s"):format(
                table_, self:wrap(command.from), self:wrap(command.to))
        elseif command.type == "dropIndex" then
            statements[#statements + 1] = self.driver == "mysql"
                and ("alter table %s drop index %s"):format(table_, self:wrap(command.name))
                or ("drop index %s"):format(self:wrap(command.name))
        end
    end
    for _, index in ipairs(blueprint.indexes) do
        statements[#statements + 1] = self:compileIndex(blueprint, index)
    end
    if self.driver ~= "sqlite" then
        for _, foreign in ipairs(blueprint.foreigns) do
            statements[#statements + 1] = ("alter table %s add %s"):format(table_, self:compileForeign(foreign))
        end
    end
    return statements
end

function Grammar:compileDrop(table_, ifExists)
    return ("drop table %s%s"):format(ifExists and "if exists " or "", self:wrap(table_))
end

function Grammar:compileRename(from, to)
    return ("alter table %s rename to %s"):format(self:wrap(from), self:wrap(to))
end

function Grammar:compileTables()
    if self.driver == "sqlite" then
        return "select name from sqlite_master where type = 'table' and name not like 'sqlite_%' order by name"
    elseif self.driver == "mysql" then
        return "select table_name as name from information_schema.tables where table_schema = database() order by table_name"
    end
    return "select table_name as name from information_schema.tables where table_schema = current_schema() order by table_name"
end

function Grammar:compileColumns(table_)
    if self.driver == "sqlite" then
        return ("select name from pragma_table_info(%s) order by cid"):format(self:quote(table_))
    elseif self.driver == "mysql" then
        return ("select column_name as name from information_schema.columns where table_schema = database() and table_name = %s order by ordinal_position"):format(self:quote(table_))
    end
    return ("select column_name as name from information_schema.columns where table_schema = current_schema() and table_name = %s order by ordinal_position"):format(self:quote(table_))
end

return Grammar
