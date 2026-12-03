--- In-process kernel benchmark. Run from the project root:
---
---   lua benchmarks/bench.lua [iterations]
---
--- Boots the application once, then pushes requests through the full HTTP
--- kernel (routing, middleware pipeline, response) without a socket. The
--- matching script for real Laravel is benchmarks/laravel/bench.php.

local iterations = tonumber(arg[1]) or 2000

local app = assert(loadfile("bootstrap/app.lua"))(".")
local Facades = require("Illuminate.Support.Facades")
local Request = require("Illuminate.Http.Request")
local Json = require("Illuminate.Support.Json")
local socket = require("socket")

local config = app:make("config")
config:set("app.env", "testing")
config:set("app.debug", false)
config:set("database.default", "testing")
config:set("logging.path", "/dev/null")
app:boot()

local migrator = app:make("migrator")
migrator:fresh()

local User = require("App.Models.User")
local Post = require("App.Models.Post")
local user = User.create({ name = "Bench", email = "bench@example.com" })
for i = 1, 50 do
    Post.create({ user_id = user.id, title = "Post " .. i, body = "Body " .. i, published = true })
end

local items = {}
for i = 1, 100 do items[i] = { id = i, name = "Item <" .. i .. ">" } end

app:make("view"):addLocation("benchmarks/views")

Facades.Route.get("/_bench/json", function()
    return { pong = true, framework = "Laravel", language = "Lua" }
end)
Facades.Route.get("/_bench/blade", function()
    return view("list", { items = items })
end)
Facades.Route.get("/_bench/eloquent", function()
    return Post.with("user"):limit(50):get()
end)

local results = {}
for _, scenario in ipairs({ "json", "blade", "eloquent" }) do
    local uri = "/_bench/" .. scenario
    local length
    for _ = 1, 50 do app:handle(Request.create(uri)) end -- warm up

    collectgarbage()
    local started = socket.gettime()
    for _ = 1, iterations do
        local response = app:handle(Request.create(uri))
        assert(response:getStatusCode() == 200, response:getContent())
        length = #response:getContent()
    end
    local elapsed = socket.gettime() - started
    results[scenario] = {
        requests_per_second = math.floor(iterations / elapsed + 0.5),
        ms_per_request = tonumber(("%.4f"):format(elapsed / iterations * 1000)),
        response_bytes = length,
    }
end

print(Json.encode({
    runtime = _VERSION,
    iterations = iterations,
    memory_mb = tonumber(("%.1f"):format(collectgarbage("count") / 1024)),
    results = results,
}, true))
