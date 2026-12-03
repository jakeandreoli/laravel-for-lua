--- Illuminate\Foundation\Application
--
--   return Application.configure(basePath)
--       :withRouting({ web = "routes/web.lua", api = "routes/api.lua", commands = "routes/console.lua", health = "/up" })
--       :withMiddleware(function(middleware) ... end)
--       :withExceptions(function(exceptions) ... end)
--       :create()

local class = require("Illuminate.Support.class")
local Arr = require("Illuminate.Support.Arr")
local Env = require("Illuminate.Support.Env")
local Container = require("Illuminate.Container.Container")
local ConfigRepository = require("Illuminate.Config.Repository")
local Dispatcher = require("Illuminate.Events.Dispatcher")
local Pipeline = require("Illuminate.Pipeline.Pipeline")
local Router = require("Illuminate.Routing.Router")
local UrlGenerator = require("Illuminate.Routing.UrlGenerator")
local Response = require("Illuminate.Http.Response")
local Filesystem = require("Illuminate.Filesystem.Filesystem")
local ExceptionHandler = require("Illuminate.Foundation.ExceptionHandler")

local Application = class("Application", Container)

Application.VERSION = "13.0.0-lua"

function Application:__construct(basePath)
    Container.__construct(self)
    self.basePathValue = (basePath or "."):gsub("/+$", "")
    self.serviceProviders = {}
    self.booted = false
    self.globalMiddleware = {}
    self.routeFiles = {}
    self.terminatingCallbacks = {}

    Container.setInstance(self)
    self:instance("app", self)
    self:registerAutoloader()
    require("Illuminate.Support.helpers")
    self:registerCoreServices()
end

-- Paths ---------------------------------------------------------------------------

function Application:basePath(path)
    if path and path ~= "" then return self.basePathValue .. "/" .. path:gsub("^/+", "") end
    return self.basePathValue
end

function Application:path(path) return self:basePath("app" .. (path and "/" .. path or "")) end
function Application:configPath(path) return self:basePath("config" .. (path and "/" .. path or "")) end
function Application:databasePath(path) return self:basePath("database" .. (path and "/" .. path or "")) end
function Application:publicPath(path) return self:basePath("public" .. (path and "/" .. path or "")) end
function Application:resourcePath(path) return self:basePath("resources" .. (path and "/" .. path or "")) end
function Application:storagePath(path) return self:basePath("storage" .. (path and "/" .. path or "")) end

function Application:version() return Application.VERSION end

function Application:environment(...)
    local current = self:bound("config") and self:make("config"):get("app.env") or Env.get("APP_ENV", "production")
    local candidates = { ... }
    if #candidates == 0 then return current end
    return Arr.contains(Arr.flatten(candidates), current)
end

function Application:isLocal() return self:environment() == "local" end
function Application:isProduction() return self:environment() == "production" end
function Application:runningUnitTests() return self:environment() == "testing" end

--- PSR-4, but make it Lua: App.Models.User → app/Models/User.lua
function Application:registerAutoloader()
    local roots = { App = "app", Database = "database", Tests = "tests" }
    local base = self.basePathValue
    table.insert(package.searchers, 2, function(module)
        local root, rest = module:match("^(%a+)%.(.+)$")
        if not root or not roots[root] then return nil end
        local path = base .. "/" .. roots[root] .. "/" .. rest:gsub("%.", "/") .. ".lua"
        local chunk, err = loadfile(path)
        -- No loader data: `require` would return it as a second value, which
        -- leaks into argument lists like user:hasMany(require("App.Models.Post")).
        if chunk then return chunk end
        if Filesystem.exists(path) then error(err, 0) end
        return "\n\tno file '" .. path .. "'"
    end)
end

-- Bootstrapping -------------------------------------------------------------------

function Application:registerCoreServices()
    local app = self

    Env.load(self:basePath(".env"))

    local config = ConfigRepository.new()
    for _, file in ipairs(Filesystem.files(self:configPath(), "%.lua$")) do
        local chunk, err = loadfile(self:configPath(file))
        if not chunk then error(("Unable to load config file [%s]: %s"):format(file, err), 0) end
        config:set((file:gsub("%.lua$", "")), chunk())
    end
    self:instance("config", config)

    math.randomseed(os.time())

    self:singleton("events", function() return Dispatcher.new(app) end)
    self:singleton("router", function() return Router.new(app, app:make("events")) end)
    self:singleton("url", function()
        return UrlGenerator.new(app:make("router"), config:get("app.url", "http://localhost"))
    end)
    self:singleton("exceptions", function() return ExceptionHandler.new(app) end)

    self:singleton("view", function()
        local Factory = require("Illuminate.View.Factory")
        local factory = Factory.new(config:get("view.paths", { app:resourcePath("views") }))
        factory:share("app", app)
        return factory
    end)

    self:singleton("log", function()
        local Logger = require("Illuminate.Log.Logger")
        local path = config:get("logging.path", app:storagePath("logs/laravel.log"))
        Filesystem.makeDirectory(Filesystem.dirname(path))
        return Logger.new(path, config:get("app.env", "production"))
    end)

    self:singleton("cache", function()
        local Cache = require("Illuminate.Cache.Repository")
        if config:get("cache.default", "array") == "file" then
            return Cache.new(Cache.FileStore.new(config:get("cache.path", app:storagePath("framework/cache"))))
        end
        return Cache.new(Cache.ArrayStore.new())
    end)

    self:singleton("db", function()
        local DatabaseManager = require("Illuminate.Database.DatabaseManager")
        return DatabaseManager.new(config:get("database", { default = "sqlite", connections = {} }))
    end)
    self:bind("schema", function() return app:make("db"):getSchemaBuilder() end)

    self:singleton("migrator", function()
        local Migrator = require("Illuminate.Database.Migrations.Migrator")
        return Migrator.new(app:make("db"):connection(), app:databasePath("migrations"),
            config:get("database.migrations", "migrations"))
    end)

    self:singleton("ai", function() return require("Illuminate.Ai.Agent").new() end)

    self:singleton("artisan", function()
        return require("Illuminate.Console.Application").new(app)
    end)

    -- Eloquent and the validator resolve their connection lazily.
    require("Illuminate.Database.Eloquent.Model").setConnectionResolver(function(name)
        return app:make("db"):connection(name)
    end)
    require("Illuminate.Validation.Validator").connectionResolver = function()
        return app:make("db"):connection()
    end
end

function Application:register(provider)
    if type(provider) == "string" then provider = require(provider) end
    if type(provider.new) == "function" then provider = provider.new(self) end
    provider:register()
    self.serviceProviders[#self.serviceProviders + 1] = provider
    if self.booted then provider:boot() end
    return provider
end

function Application:boot()
    if self.booted then return self end
    for _, provider in ipairs(self:make("config"):get("app.providers", {})) do
        self:register(provider)
    end
    for _, provider in ipairs(self.serviceProviders) do provider:boot() end
    self.booted = true
    self:loadRoutes()
    return self
end

function Application:loadRoutes()
    local router = self:make("router")
    local files = self.routeFiles

    if files.health then
        router:get(files.health, function()
            return Response.new("Application up", 200, { ["Content-Type"] = "text/plain" })
        end):name("health")
    end
    if files.web and Filesystem.exists(self:basePath(files.web)) then
        router:group({ middleware = { "web" } }, self:basePath(files.web))
    end
    if files.api and Filesystem.exists(self:basePath(files.api)) then
        router:group({ middleware = { "api" }, prefix = files.apiPrefix or "api" }, self:basePath(files.api))
    end
    if type(files.using) == "function" then files.using(router) end
end

-- HTTP kernel ---------------------------------------------------------------------

function Application:terminating(callback)
    self.terminatingCallbacks[#self.terminatingCallbacks + 1] = callback
end

function Application:handle(request)
    self:boot()
    self:instance("request", request)

    local trace
    local ok, response = xpcall(function()
        return Pipeline.new(self)
            :send(request)
            :through(self.globalMiddleware)
            :then_(function(req) return self:make("router"):dispatch(req) end)
    end, function(err)
        trace = debug.traceback("", 2)
        return err
    end)

    if not ok then
        local handler = self:make("exceptions")
        handler:reportException(response, trace)
        response = handler:toResponse(request, response, trace)
    else
        response = Response.from(response)
    end

    if not response:getHeader("Content-Type") then
        response:header("Content-Type", "text/html; charset=UTF-8")
    end
    if request:method() == "HEAD" then response.content = "" end

    for _, callback in ipairs(self.terminatingCallbacks) do callback(request, response) end
    return response
end

-- Fluent configuration (bootstrap/app.lua) -------------------------------------------

local Middleware = class("MiddlewareConfiguration")

function Middleware:__construct(app)
    self.app = app
    self.router = app:make("router")
    self.groups = { web = {}, api = {} }
end

function Middleware:append(...)
    for _, middleware in ipairs(Arr.flatten({ ... })) do
        table.insert(self.app.globalMiddleware, middleware)
    end
    return self
end

Middleware.use = Middleware.append

function Middleware:prepend(...)
    local list = Arr.flatten({ ... })
    for i = #list, 1, -1 do table.insert(self.app.globalMiddleware, 1, list[i]) end
    return self
end

function Middleware:alias(aliases)
    for name, middleware in pairs(aliases) do self.router:aliasMiddleware(name, middleware) end
    return self
end

function Middleware:group(name, middleware)
    self.groups[name] = middleware
    return self
end

function Middleware:web(options)
    for _, middleware in ipairs(Arr.wrap((options or {}).append)) do table.insert(self.groups.web, middleware) end
    return self
end

function Middleware:api(options)
    for _, middleware in ipairs(Arr.wrap((options or {}).append)) do table.insert(self.groups.api, middleware) end
    return self
end

function Middleware:apply()
    for name, middleware in pairs(self.groups) do self.router:middlewareGroup(name, middleware) end
end

local ApplicationBuilder = class("ApplicationBuilder")

function ApplicationBuilder:__construct(app)
    self.app = app
    self.middleware = Middleware.new(app)
    self.middleware:apply()
end

function ApplicationBuilder:withRouting(options)
    self.app.routeFiles = options or {}
    return self
end

function ApplicationBuilder:withMiddleware(callback)
    if callback then callback(self.middleware) end
    self.middleware:apply()
    return self
end

function ApplicationBuilder:withExceptions(callback)
    if callback then callback(self.app:make("exceptions")) end
    return self
end

function ApplicationBuilder:withProviders(providers)
    for _, provider in ipairs(providers or {}) do self.app:register(provider) end
    return self
end

function ApplicationBuilder:withCommands(commands)
    self.app.commandFiles = commands
    return self
end

function ApplicationBuilder:create() return self.app end

function Application.configure(basePath)
    return ApplicationBuilder.new(Application.new(basePath))
end

return Application
