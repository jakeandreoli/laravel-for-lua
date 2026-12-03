--- Illuminate\Database\Migrations\Migrator
--
-- A migration file returns a table:
--
--   return {
--       up = function(schema, db) schema:create("users", function(table) ... end) end,
--       down = function(schema, db) schema:dropIfExists("users") end,
--   }

local class = require("Illuminate.Support.class")
local Arr = require("Illuminate.Support.Arr")
local Filesystem = require("Illuminate.Filesystem.Filesystem")

local Migrator = class("Migrator")

function Migrator:__construct(connection, path, table_)
    self.connection = connection
    self.path = path
    self.table = table_ or "migrations"
    self.notes = {}
end

function Migrator:note(message)
    self.notes[#self.notes + 1] = message
    if self.output then self.output(message) end
end

function Migrator:repositoryExists()
    return self.connection:getSchemaBuilder():hasTable(self.table)
end

function Migrator:createRepository()
    if self:repositoryExists() then return end
    self.connection:getSchemaBuilder():create(self.table, function(t)
        t:increments("id")
        t:string("migration")
        t:integer("batch")
    end)
end

function Migrator:getMigrationFiles()
    local names = {}
    for _, file in ipairs(Filesystem.files(self.path, "%.lua$")) do
        names[#names + 1] = (file:gsub("%.lua$", ""))
    end
    return names
end

function Migrator:getRan()
    if not self:repositoryExists() then return {} end
    return self.connection:table(self.table):orderBy("batch"):orderBy("migration"):pluck("migration"):all()
end

function Migrator:resolve(name)
    local chunk, err = loadfile(self.path .. "/" .. name .. ".lua")
    if not chunk then error(("Unable to load migration [%s]: %s"):format(name, err), 0) end
    local migration = chunk()
    if type(migration) ~= "table" or type(migration.up) ~= "function" then
        error(("Migration [%s] must return a table with an up() function."):format(name), 0)
    end
    return migration
end

function Migrator:lastBatch()
    return tonumber(self.connection:table(self.table):max("batch")) or 0
end

--- Run all pending migrations. Returns the list of migrations that ran.
function Migrator:run()
    self:createRepository()
    local ran = self:getRan()
    local batch = self:lastBatch() + 1
    local executed = {}
    local schema = self.connection:getSchemaBuilder()

    for _, name in ipairs(self:getMigrationFiles()) do
        if not Arr.contains(ran, name) then
            local started = os.clock()
            self:resolve(name).up(schema, self.connection)
            self.connection:table(self.table):insert({ migration = name, batch = batch })
            executed[#executed + 1] = name
            self:note(("%s %s %.2fms DONE"):format(name, ("."):rep(math.max(3, 60 - #name)), (os.clock() - started) * 1000))
        end
    end
    if #executed == 0 then self:note("Nothing to migrate.") end
    return executed
end

local function rollbackRecords(self, records)
    local schema = self.connection:getSchemaBuilder()
    local rolledBack = {}
    for _, record in ipairs(records) do
        local migration = self:resolve(record.migration)
        local started = os.clock()
        if migration.down then migration.down(schema, self.connection) end
        self.connection:table(self.table):where("migration", record.migration):delete()
        rolledBack[#rolledBack + 1] = record.migration
        self:note(("%s %s %.2fms DONE"):format(record.migration,
            ("."):rep(math.max(3, 60 - #record.migration)), (os.clock() - started) * 1000))
    end
    if #rolledBack == 0 then self:note("Nothing to rollback.") end
    return rolledBack
end

--- Roll back the last batch (or the last `steps` migrations).
function Migrator:rollback(steps)
    if not self:repositoryExists() then
        self:note("Nothing to rollback.")
        return {}
    end
    local query = self.connection:table(self.table):orderBy("batch", "desc"):orderBy("migration", "desc")
    if steps then
        query:limit(steps)
    else
        query:where("batch", self:lastBatch())
    end
    return rollbackRecords(self, query:get():all())
end

function Migrator:reset()
    if not self:repositoryExists() then
        self:note("Nothing to rollback.")
        return {}
    end
    return rollbackRecords(self, self.connection:table(self.table)
        :orderBy("batch", "desc"):orderBy("migration", "desc"):get():all())
end

function Migrator:fresh()
    self.connection:getSchemaBuilder():dropAllTables()
    self:note("Dropped all tables successfully.")
    return self:run()
end

function Migrator:status()
    local batches = {}
    if self:repositoryExists() then
        for _, row in ipairs(self.connection:table(self.table):get():all()) do
            batches[row.migration] = row.batch
        end
    end
    local out = {}
    for _, name in ipairs(self:getMigrationFiles()) do
        out[#out + 1] = { migration = name, ran = batches[name] ~= nil, batch = batches[name] }
    end
    return out
end

return Migrator
