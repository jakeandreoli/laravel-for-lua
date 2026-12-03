--- Illuminate\Database\Schema\Builder
--
--   Schema:create("flights", function(table)
--       table:id()
--       table:string("name")
--       table:timestamps()
--   end)

local class = require("Illuminate.Support.class")
local Arr = require("Illuminate.Support.Arr")
local Blueprint = require("Illuminate.Database.Schema.Blueprint")
local Grammar = require("Illuminate.Database.Schema.Grammar")

local Builder = class("SchemaBuilder")

function Builder:__construct(connection)
    self.connection = connection
    self.grammar = Grammar.new(connection:getDriverName())
end

local function run(self, statements)
    for _, sql in ipairs(statements) do self.connection:statement(sql) end
end

function Builder:create(table_, callback)
    local blueprint = Blueprint.new(table_)
    callback(blueprint)
    run(self, self.grammar:compileCreate(blueprint))
end

function Builder:table(table_, callback)
    local blueprint = Blueprint.new(table_)
    callback(blueprint)
    run(self, self.grammar:compileAlter(blueprint))
end

function Builder:drop(table_) run(self, { self.grammar:compileDrop(table_, false) }) end
function Builder:dropIfExists(table_) run(self, { self.grammar:compileDrop(table_, true) }) end
function Builder:rename(from, to) run(self, { self.grammar:compileRename(from, to) }) end

function Builder:getTables()
    return Arr.pluck(self.connection:select(self.grammar:compileTables()), "name")
end

function Builder:hasTable(table_) return Arr.contains(self:getTables(), table_) end

function Builder:getColumnListing(table_)
    return Arr.pluck(self.connection:select(self.grammar:compileColumns(table_)), "name")
end

function Builder:hasColumn(table_, column)
    return Arr.contains(self:getColumnListing(table_), column)
end

function Builder:hasColumns(table_, columns)
    local existing = self:getColumnListing(table_)
    for _, column in ipairs(columns) do
        if not Arr.contains(existing, column) then return false end
    end
    return true
end

function Builder:dropAllTables()
    local sqlite = self.connection:getDriverName() == "sqlite"
    if sqlite then self.connection:statement("PRAGMA foreign_keys = OFF") end
    for _, table_ in ipairs(self:getTables()) do
        self.connection:statement(self.grammar:compileDrop(table_, true)
            .. (self.connection:getDriverName() == "pgsql" and " cascade" or ""))
    end
    if sqlite then self.connection:statement("PRAGMA foreign_keys = ON") end
end

return Builder
