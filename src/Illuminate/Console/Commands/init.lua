--- The built-in Artisan commands.

local Arr = require("Illuminate.Support.Arr")
local Str = require("Illuminate.Support.Str")
local Filesystem = require("Illuminate.Filesystem.Filesystem")

local stubs = {}

stubs.model = [[
local Model = require("Illuminate.Database.Eloquent.Model")

local {{ class }} = Model.extend("{{ class }}", {
    fillable = {},
    casts = {},
    relations = {},
})

return {{ class }}
]]

stubs.controller = [[
local Controller = require("Illuminate.Routing.Controller")

local {{ class }} = Controller.extend("{{ class }}")

function {{ class }}:__invoke(request)
    --
end

return {{ class }}
]]

stubs.resourceController = [[
local Controller = require("Illuminate.Routing.Controller")

local {{ class }} = Controller.extend("{{ class }}")

--- Display a listing of the resource.
function {{ class }}:index(request)
    --
end

--- Show the form for creating a new resource.
function {{ class }}:create(request)
    --
end

--- Store a newly created resource in storage.
function {{ class }}:store(request)
    --
end

--- Display the specified resource.
function {{ class }}:show(request, id)
    --
end

--- Show the form for editing the specified resource.
function {{ class }}:edit(request, id)
    --
end

--- Update the specified resource in storage.
function {{ class }}:update(request, id)
    --
end

--- Remove the specified resource from storage.
function {{ class }}:destroy(request, id)
    --
end

return {{ class }}
]]

stubs.migrationCreate = [[
return {
    --- Run the migrations.
    up = function(schema)
        schema:create("{{ table }}", function(table)
            table:id()
            table:timestamps()
        end)
    end,

    --- Reverse the migrations.
    down = function(schema)
        schema:dropIfExists("{{ table }}")
    end,
}
]]

stubs.migration = [[
return {
    --- Run the migrations.
    up = function(schema)
        --
    end,

    --- Reverse the migrations.
    down = function(schema)
        --
    end,
}
]]

stubs.middleware = [[
local {{ class }} = {}
{{ class }}.__index = {{ class }}

function {{ class }}.new() return setmetatable({}, {{ class }}) end

--- Handle an incoming request.
function {{ class }}:handle(request, next)
    return next(request)
end

return {{ class }}
]]

stubs.provider = [[
local ServiceProvider = require("Illuminate.Support.ServiceProvider")

local {{ class }} = ServiceProvider.extend("{{ class }}")

--- Register services.
function {{ class }}:register()
    --
end

--- Bootstrap services.
function {{ class }}:boot()
    --
end

return {{ class }}
]]

stubs.test = [[
describe("{{ class }}", function()
    it("returns a successful response", function()
        http.get("/"):assertStatus(200)
    end)
end)
]]

local function render(stub, replacements)
    return (stub:gsub("{{ (%w+) }}", replacements))
end

local function generate(command, kind, path, contents)
    if Filesystem.exists(path) and not command:option("force") then
        command:alert("ERROR", kind .. " already exists.", "error")
        return false
    end
    Filesystem.makeDirectory(Filesystem.dirname(path))
    Filesystem.put(path, contents)
    local relative = path:sub(#command.app:basePath() + 2)
    command:alert("INFO", ("%s [%s] created successfully."):format(kind, relative), "question")
    return true
end

local function requireName(command, kind)
    local name = command:argument(1)
    if not name then error(("Not enough arguments (missing: \"name\"). Usage: make:%s {name}"):format(kind), 0) end
    return (name:gsub("%.lua$", ""))
end

return function(artisan)
    local app = artisan.app

    local function register(name, description, handle)
        artisan:register({ name = name, description = description, handle = handle })
    end

    -- Meta ----------------------------------------------------------------------

    register("list", "List commands", function(command)
        command:line(("Laravel Framework %s"):format(command:style(app:version(), "info")))
        command:newLine()
        command:comment("Usage:")
        command:line("  lua artisan <command> [arguments] [--options]")
        command:newLine()
        command:comment("Available commands:")
        local namespace
        for _, definition in ipairs(artisan:all()) do
            local group = definition.name:match("^([^:]+):")
            if group ~= namespace and group then
                command:line(" " .. command:style(group, "comment"))
            end
            namespace = group
            command:line(("  %s%s%s"):format(command:style(definition.name, "info"),
                (" "):rep(math.max(2, 24 - #definition.name)), definition.description or ""))
        end
    end)

    register("about", "Display basic information about your application", function(command)
        local config = app:make("config")
        command:newLine()
        command:line("  " .. command:style("Environment", "info"))
        command:twoColumn("Application Name", config:get("app.name", "Laravel"))
        command:twoColumn("Laravel Version", app:version())
        command:twoColumn("Lua Version", (_VERSION:gsub("^Lua ", "")))
        command:twoColumn("PHP Version", "none, finally")
        command:twoColumn("Composer Version", "LuaRocks, on a good day")
        command:twoColumn("Environment", config:get("app.env", "production"))
        command:twoColumn("Debug Mode", config:get("app.debug") and "ENABLED" or "OFF")
        command:twoColumn("URL", (config:get("app.url", "localhost"):gsub("^https?://", "")))
        command:newLine()
        command:line("  " .. command:style("Drivers", "info"))
        command:twoColumn("Cache", config:get("cache.default", "array"))
        command:twoColumn("Database", config:get("database.default", "sqlite"))
        command:twoColumn("Logs", "single")
        command:twoColumn("AI", "vibes")
        command:newLine()
        command:line("  " .. command:style("Maintenance", "info"))
        command:twoColumn("Maintained", "no")
        command:twoColumn("Code reviewed by a human", "no")
        command:twoColumn("Array indexes start at", "1")
        command:newLine()
    end)

    register("env", "Display the current framework environment", function(command)
        command:alert("INFO", ("The application environment is [%s]."):format(app:environment()))
    end)

    register("inspire", "Display an inspiring quote", function(command)
        command:newLine()
        command:line("  " .. require("Illuminate.Foundation.Inspiring").quote())
        command:newLine()
    end)

    register("key:generate", "Set the application key", function(command)
        local key = "base64:" .. Str.random(43) .. "="
        local path = app:basePath(".env")
        if command:option("show") then
            command:line(command:style(key, "comment"))
            return
        end
        if not Filesystem.exists(path) then
            error("No .env file found. Copy .env.example to .env first.", 0)
        end
        local contents = Filesystem.get(path)
        if contents:match("\nAPP_KEY=[^\n]*") or contents:match("^APP_KEY=[^\n]*") then
            contents = contents:gsub("APP_KEY=[^\n]*", ("APP_KEY=" .. key):gsub("%%", "%%%%"), 1)
        else
            contents = contents .. "\nAPP_KEY=" .. key .. "\n"
        end
        Filesystem.put(path, contents)
        command:alert("INFO", "Application key set successfully.")
    end)

    -- Serving -------------------------------------------------------------------

    register("serve", "Serve the application on the Lua development server", function(command)
        local Server = require("Illuminate.Foundation.Server")
        app:boot()
        Server.new(app, command:option("host", "127.0.0.1"), command:option("port", 8000))
            :start(function(text) command:line(text) end)
    end)

    register("route:list", "List all registered routes", function(command)
        app:boot()
        local routes = app:make("router"):getRoutes()
        if #routes == 0 then
            command:alert("ERROR", "Your application doesn't have any routes.", "error")
            return
        end
        command:newLine()
        for _, route in ipairs(routes) do
            local methods = Arr.copy(route.methods)
            for i = #methods, 1, -1 do
                if methods[i] == "HEAD" then table.remove(methods, i) end
            end
            local method = #methods > 5 and "ANY" or table.concat(methods, "|")
            local uri = route.isFallback and "{fallback}" or route:uri():gsub("^/", "")
            if uri == "" then uri = "/" end
            local right = (route:getName() and (route:getName() .. " › ") or "") .. route:actionName()
            local left = ("%-9s %s"):format(method, uri)
            command:twoColumn(left, right, 96)
        end
        command:newLine()
        command:line((" "):rep(74) .. command:style(("Showing [%d] routes"):format(#routes), "info"))
        command:newLine()
    end)

    -- Database ------------------------------------------------------------------

    local function migrator(command)
        local instance = app:make("migrator")
        instance.output = function(message) command:line("  " .. message) end
        return instance
    end

    register("migrate", "Run the database migrations", function(command)
        local instance = migrator(command)
        if not instance:repositoryExists() then
            command:alert("INFO", "Preparing database.")
            instance:createRepository()
            command:line("  Creating migration table " .. ("."):rep(34) .. " DONE")
        end
        command:alert("INFO", "Running migrations.")
        instance:run()
        command:newLine()
        if command:option("seed") then command:call("db:seed") end
    end)

    register("migrate:rollback", "Rollback the last database migration", function(command)
        command:alert("INFO", "Rolling back migrations.")
        migrator(command):rollback(tonumber(command:option("step")))
        command:newLine()
    end)

    register("migrate:reset", "Rollback all database migrations", function(command)
        command:alert("INFO", "Rolling back migrations.")
        migrator(command):reset()
        command:newLine()
    end)

    register("migrate:refresh", "Reset and re-run all migrations", function(command)
        command:call("migrate:reset")
        command:call("migrate")
    end)

    register("migrate:fresh", "Drop all tables and re-run all migrations", function(command)
        command:alert("INFO", "Dropping all tables and running migrations.")
        migrator(command):fresh()
        command:newLine()
        if command:option("seed") then command:call("db:seed") end
    end)

    register("migrate:status", "Show the status of each migration", function(command)
        local rows = {}
        for _, status in ipairs(migrator(command):status()) do
            rows[#rows + 1] = {
                status.migration,
                status.ran and ("[" .. status.batch .. "] Ran") or "Pending",
            }
        end
        if #rows == 0 then
            command:alert("INFO", "No migrations found.")
            return
        end
        command:newLine()
        command:table({ "Migration name", "Batch / Status" }, rows)
        command:newLine()
    end)

    register("db:seed", "Seed the database with records", function(command)
        local class = command:option("class", "DatabaseSeeder")
        local seeder = require("Database.seeders." .. class)
        command:alert("INFO", "Seeding database.")
        if type(seeder) == "function" then
            seeder(app)
        else
            seeder.run(seeder, app)
        end
        command:line("  Database\\Seeders\\" .. class .. " " .. ("."):rep(30) .. " DONE")
        command:newLine()
    end)

    -- Generators ----------------------------------------------------------------

    register("make:model", "Create a new Eloquent model class", function(command)
        local name = requireName(command, "model")
        local created = generate(command, "Model", app:path("Models/" .. name .. ".lua"),
            render(stubs.model, { class = Str.afterLast(name, "/") }))
        if created and (command:option("migration") or command:option("m")) then
            command:call("make:migration", { "create_" .. Str.snake(Str.plural(Str.afterLast(name, "/"))) .. "_table" })
        end
        if created and (command:option("controller") or command:option("c")) then
            command:call("make:controller", { name .. "Controller", ["resource"] = command:option("resource") })
        end
    end)

    register("make:controller", "Create a new controller class", function(command)
        local name = requireName(command, "controller")
        local stub = (command:option("resource") or command:option("r") or command:option("api"))
            and stubs.resourceController or stubs.controller
        generate(command, "Controller", app:path("Http/Controllers/" .. name .. ".lua"),
            render(stub, { class = Str.afterLast(name, "/") }))
    end)

    register("make:migration", "Create a new migration file", function(command)
        local name = Str.snake(requireName(command, "migration"))
        local table_ = command:option("create") or name:match("^create_(.+)_table$")
        local file = ("%s_%s.lua"):format(os.date("!%Y_%m_%d_%H%M%S"), name)
        local stub = table_ and render(stubs.migrationCreate, { table = table_ }) or stubs.migration
        generate(command, "Migration", app:databasePath("migrations/" .. file), stub)
    end)

    register("make:middleware", "Create a new HTTP middleware class", function(command)
        local name = requireName(command, "middleware")
        generate(command, "Middleware", app:path("Http/Middleware/" .. name .. ".lua"),
            render(stubs.middleware, { class = Str.afterLast(name, "/") }))
    end)

    register("make:provider", "Create a new service provider class", function(command)
        local name = requireName(command, "provider")
        generate(command, "Provider", app:path("Providers/" .. name .. ".lua"),
            render(stubs.provider, { class = Str.afterLast(name, "/") }))
    end)

    register("make:test", "Create a new test file", function(command)
        local name = requireName(command, "test")
        generate(command, "Test", app:basePath("tests/" .. name .. ".lua"),
            render(stubs.test, { class = Str.afterLast(name, "/") }))
    end)

    -- Testing -------------------------------------------------------------------

    register("test", "Run the application tests", function(command)
        local Runner = require("Illuminate.Testing.Runner")
        local runner = Runner.new({
            writer = artisan.writer, colors = artisan.colors, filter = command:option("filter"),
        })
        local config = app:make("config")
        config:set("app.env", "testing")
        if config:get("database.connections.testing") then config:set("database.default", "testing") end
        app:boot()

        --- The RefreshDatabase trait, as a function.
        local function refreshDatabase()
            local migrator = app:make("migrator")
            migrator.output = nil
            migrator:fresh()
        end

        local directory = app:basePath("tests")
        local files = {}
        local function collect(path, prefix)
            for _, entry in ipairs(Filesystem.files(path)) do
                if Filesystem.isDirectory(path .. "/" .. entry) then
                    collect(path .. "/" .. entry, prefix .. entry .. "/")
                elseif entry:match("Test%.lua$") or entry:match("_test%.lua$") then
                    files[#files + 1] = prefix .. entry
                end
            end
        end
        collect(directory, "")

        local only = command:argument(1)
        for _, file in ipairs(files) do
            if not only or file:find(only, 1, true) then
                runner:loadFile(directory .. "/" .. file, { app = app, http = Runner.http(app), refreshDatabase = refreshDatabase })
            end
        end
        return runner:run() and 0 or 1
    end)

    -- Tinker --------------------------------------------------------------------

    register("tinker", "Interact with your application", function(command)
        app:boot()
        local env = setmetatable({}, { __index = _G })
        for name, facade in pairs(require("Illuminate.Support.Facades")) do env[name] = facade end
        env.Str, env.Arr = Str, Arr
        command:line(("Lua Shell (%s) — Laravel %s. Type `exit` to leave."):format(_VERSION, app:version()))
        while true do
            command:write("> ")
            local line = io.read("l")
            if not line or line == "exit" or line == "quit" then break end
            local chunk = load("return " .. line, "=tinker", "t", env) or load(line, "=tinker", "t", env)
            if not chunk then
                command:line(command:style("   PARSE ERROR  Syntax error.", "warn"))
            else
                local results = table.pack(pcall(chunk))
                if not results[1] then
                    local err = results[2]
                    command:line(command:style("   ERROR  " .. tostring(type(err) == "table" and err.message or err), "warn"))
                elseif results.n > 1 then
                    for i = 2, results.n do
                        local value = results[i]
                        if type(value) == "table" then
                            local ok, json = pcall(require("Illuminate.Support.Json").encode, value, true)
                            command:line("= " .. (ok and json or tostring(value)))
                        else
                            command:line("= " .. (type(value) == "string" and ("%q"):format(value) or tostring(value)))
                        end
                    end
                end
            end
        end
    end)

    -- The AI-first developer experience -------------------------------------------

    register("boost:install", "Install the AI guidelines your agent will ignore", function(command)
        command:alert("BOOST", "Supercharging your AI-assisted development experience.")
        for _, step in ipairs({
            "Installing MCP server", "Generating guidelines for 9 competing agents",
            "Publishing 14 markdown files nobody will read", "Detecting starter kit (found: all of them)",
            "Teaching the agent what Lua is", "Reticulating splines",
        }) do
            command:twoColumn(step, command:style("DONE", "info"))
        end
        command:newLine()
        command:line("  Nothing was installed. This is the most reliable AI integration you will use today.")
        command:newLine()
    end)

    register("ai:prompt", "Ask the first-party AI SDK a question", function(command)
        local message = table.concat(command.arguments, " ")
        if message == "" then message = "How do I center a div?" end
        local reply = app:make("ai"):prompt(message)
        command:newLine()
        command:line("  " .. command:style(reply.model, "muted"))
        command:line("  " .. reply.text)
        command:newLine()
        command:muted(("  %d tokens billed. No model was contacted."):format(reply.usage.billed_tokens))
        command:newLine()
    end)

    register("ai:swarm", "Deploy a swarm of agents to agree with each other", function(command)
        local count = tonumber(command:option("agents")) or 4
        local task = table.concat(command.arguments, " ")
        local result = app:make("ai"):swarm(count, task ~= "" and task or nil)
        command:alert("SWARM", ("Orchestrating %d agents: %s"):format(result.agents, result.task))
        for _, turn in ipairs(result.transcript) do
            command:line(("  %s → %s: %s"):format(command:style(turn.from, "info"), turn.to, turn.text))
        end
        command:newLine()
        command:line("  Consensus reached. Work completed: " .. result.work_completed .. ".")
        command:muted(("  %d tokens billed."):format(result.usage.billed_tokens))
        command:newLine()
    end)

    -- Sully ---------------------------------------------------------------------

    local sullyFallback = { "I'm at the Cape. Whatevah it is, no. Closed." }

    register("sully", "Escalate your problem to the Head of Security", function(command)
        local pool = sullyFallback
        local path = app:basePath(".github/sully.json")
        if Filesystem.exists(path) then
            local ok, data = pcall(require("Illuminate.Support.Json").decode, Filesystem.get(path))
            local key = (command:option("pr") and "pull_requests") or (command:option("weekly") and "weekly") or "issues"
            if ok and type(data) == "table" and type(data[key]) == "table" and #data[key] > 0 then
                pool = data[key]
            end
        end
        command:newLine()
        command:line("  " .. pool[math.random(#pool)])
        command:newLine()
        command:muted("  — Sully, Head a Security (he's at the Cape)")
        command:newLine()
    end)

    -- Startups ------------------------------------------------------------------

    register("make:startup", "Create a new venture-backed startup (product not included)", function(command)
        local name = requireName(command, "startup")
        local slug = Str.slug(name)
        local directory = app:storagePath("startup/" .. slug)
        if Filesystem.exists(directory .. "/PITCH.md") and not command:option("force") then
            command:alert("ERROR", "Startup already exists. It has already pivoted.", "error")
            return false
        end
        Filesystem.makeDirectory(directory)

        local files = {
            ["PITCH.md"] = table.concat({
                "# " .. name,
                "",
                "## The Problem",
                "",
                "People have problems.",
                "",
                "## The Solution",
                "",
                name .. " is an AI-native, agent-first platform that leverages AI to AI your AI.",
                "",
                "## Traction",
                "",
                "- 0 users (pre-launch)",
                "- 0 revenue (pre-revenue)",
                "- 0 product (pre-product)",
                "- 1 waitlist (see WAITLIST.md)",
                "",
                "## The Ask",
                "",
                "$57,000,000 at a valuation we will tell you after you say yes.",
                "",
                "## The Team",
                "",
                "- A stapler (CEO)",
                "- Sully (Security, remote, unreachable)",
                "- An AI (everything else)",
                "",
            }, "\n"),
            ["PRICING.md"] = table.concat({
                "# Pricing",
                "",
                "| | Free | Pro | Enterprise |",
                "| --- | --- | --- | --- |",
                "| Price | $0 | $20/mo | Contact sales |",
                "| The product | No | No | No |",
                "| A dashboard | Yes | Yes, darker | Yes, with your logo |",
                "| AI | Yes | More AI | The most AI |",
                "| Support | No | No | Gary |",
                "",
            }, "\n"),
            ["WAITLIST.md"] = table.concat({
                "# Waitlist",
                "",
                "You're on the list! You are number 1 of 1.",
                "",
                "We'll email you when " .. name .. " launches. We do not have your email.",
                "",
            }, "\n"),
        }
        for _, file in ipairs({ "PITCH.md", "PRICING.md", "WAITLIST.md" }) do
            Filesystem.put(directory .. "/" .. file, files[file])
            command:twoColumn("storage/startup/" .. slug .. "/" .. file, command:style("DONE", "info"))
        end
        command:alert("INFO", ("Startup [%s] created successfully. No product was generated."):format(name))
    end)

    -- Linting -------------------------------------------------------------------

    register("shrimp:check", "Enforce the Code of Conduct's shrimp rule", function(command)
        local ignored = {}
        local ignoreFile = app:basePath(".shrimpignore")
        if Filesystem.exists(ignoreFile) then
            for line in Filesystem.get(ignoreFile):gmatch("[^\r\n]+") do
                line = Str.trim(line)
                if line ~= "" and line:sub(1, 1) ~= "#" then ignored[#ignored + 1] = line end
            end
        end
        local function isIgnored(path)
            for _, pattern in ipairs(ignored) do
                if path == pattern or (pattern:sub(-1) == "/" and path:sub(1, #pattern) == pattern) then
                    return true
                end
            end
            return false
        end

        local handle = io.popen("cd '" .. app:basePath():gsub("'", "'\\''") .. "' && git ls-files 2>/dev/null")
        local violations, scanned = {}, 0
        for path in (handle and handle:lines() or function() end) do
            if not isIgnored(path) and Filesystem.exists(app:basePath(path)) then
                scanned = scanned + 1
                local number = 0
                for line in (Filesystem.get(app:basePath(path)) .. "\n"):gmatch("(.-)\r?\n") do
                    number = number + 1
                    if line:lower():find("shrimp", 1, true) then
                        violations[#violations + 1] = ("%s:%d"):format(path, number)
                    end
                end
            end
        end
        if handle then handle:close() end

        if #violations > 0 then
            command:alert("ERROR", "Shrimp detected. See the Code of Conduct.", "error")
            for _, violation in ipairs(violations) do command:line("  " .. violation) end
            command:newLine()
            command:line("  Remove it. Do not ask why. Do not add the file to .shrimpignore, Derek.")
            command:newLine()
            return 1
        end
        command:alert("INFO", ("No new shrimp found in %d files. %d grandfathered paths were not inspected."):format(scanned, #ignored))
    end)

    register("cloud:deploy", "Deploy your application to the cloud", function(command)
        command:alert("CLOUD", "Deploying to Laravel Cloud.")
        command:twoColumn("Detecting PHP version", command:style("FAILED", "warn"))
        command:newLine()
        command:line("  This is a Lua application. Have you considered a five dollar VPS and `lua artisan serve`?")
        command:newLine()
        return 1
    end)
end
