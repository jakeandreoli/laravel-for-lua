--- Global helper functions. Laravel pollutes the global namespace with
--- helpers; in the interest of a faithful port, so do we.

local Arr = require("Illuminate.Support.Arr")
local Str = require("Illuminate.Support.Str")
local Env = require("Illuminate.Support.Env")
local Json = require("Illuminate.Support.Json")
local Collection = require("Illuminate.Support.Collection")
local Container = require("Illuminate.Container.Container")
local Response = require("Illuminate.Http.Response")
local HttpException = require("Illuminate.Http.HttpException")

local function define(name, fn)
    if rawget(_G, name) == nil then rawset(_G, name, fn) end
end

define("app", function(abstract, parameters)
    local container = Container.getInstance()
    if abstract == nil then return container end
    return container:make(abstract, parameters)
end)

define("env", function(key, default) return Env.get(key, default) end)

define("config", function(key, default)
    local repository = app("config")
    if key == nil then return repository end
    if type(key) == "table" then return repository:set(key) end
    return repository:get(key, default)
end)

define("collect", function(items) return Collection.new(items) end)
define("e", Str.e)
define("data_get", Arr.get)
define("data_set", Arr.set)

define("value", function(v, ...)
    if type(v) == "function" then return v(...) end
    return v
end)

define("tap", function(v, callback)
    if callback then callback(v) end
    return v
end)

define("with", function(v, callback)
    if callback then return callback(v) end
    return v
end)

define("blank", function(v)
    if v == nil then return true end
    if type(v) == "string" then return Str.trim(v) == "" end
    if type(v) == "table" then
        if type(v.isEmpty) == "function" then return v:isEmpty() end
        return next(v) == nil
    end
    return false
end)

define("filled", function(v) return not blank(v) end)

define("now", function(format) return os.date(format or "!%Y-%m-%d %H:%M:%S") end)
define("today", function() return os.date("!%Y-%m-%d") end)

define("retry", function(times, callback, sleepSeconds)
    local lastError
    for attempt = 1, times do
        local ok, result = pcall(callback, attempt)
        if ok then return result end
        lastError = result
        if sleepSeconds and attempt < times then os.execute("sleep " .. tonumber(sleepSeconds)) end
    end
    error(lastError, 0)
end)

define("rescue", function(callback, default)
    local ok, result = pcall(callback)
    if ok then return result end
    return value(default, result)
end)

-- Paths ---------------------------------------------------------------------------

define("base_path", function(path) return app():basePath(path) end)
define("app_path", function(path) return app():path(path) end)
define("config_path", function(path) return app():configPath(path) end)
define("database_path", function(path) return app():databasePath(path) end)
define("public_path", function(path) return app():publicPath(path) end)
define("resource_path", function(path) return app():resourcePath(path) end)
define("storage_path", function(path) return app():storagePath(path) end)

-- HTTP ----------------------------------------------------------------------------

local responseFactory = {}

function responseFactory:make(content, status, headers) return Response.new(content, status, headers) end
function responseFactory:json(data, status, headers) return Response.json_(data, status, headers) end
function responseFactory:noContent(status, headers) return Response.noContent(status, headers) end
function responseFactory:redirectTo(path, status, headers) return Response.redirect(path, status, headers) end
function responseFactory:view(name, data, status, headers)
    return Response.new(app("view"):make(name, data):render(), status, headers)
end

define("response", function(content, status, headers)
    if content == nil and status == nil then return responseFactory end
    return Response.new(content, status, headers)
end)

local redirector = {}

function redirector:to(path, status) return Response.redirect(app("url"):to(path), status) end
function redirector:route(name, parameters, status)
    return Response.redirect(app("url"):route(name, parameters), status)
end
function redirector:back(status)
    local request = app():bound("request") and app("request")
    return Response.redirect(request and request:header("Referer") or "/", status)
end
function redirector:away(url, status) return Response.redirect(url, status) end

define("redirect", function(path, status)
    if path == nil then return redirector end
    return redirector:to(path, status)
end)

define("back", function(status) return redirector:back(status) end)
define("to_route", function(name, parameters, status) return redirector:route(name, parameters, status) end)

define("request", function(key, default)
    local current = app("request")
    if key == nil then return current end
    return current:input(key, default)
end)

define("route", function(name, parameters, absolute) return app("url"):route(name, parameters, absolute) end)
define("url", function(path)
    if path == nil then return app("url") end
    return app("url"):to(path)
end)
define("asset", function(path) return app("url"):asset(path) end)

define("abort", function(status, message, headers)
    error(HttpException.new(status, message, headers), 0)
end)
define("abort_if", function(condition, status, message, headers)
    if condition then abort(status, message, headers) end
end)
define("abort_unless", function(condition, status, message, headers)
    if not condition then abort(status, message, headers) end
end)

define("view", function(name, data)
    local factory = app("view")
    if name == nil then return factory end
    return factory:make(name, data)
end)

define("validator", function(data, rules, messages)
    return require("Illuminate.Validation.Validator").make(data, rules, messages)
end)

define("csrf_token", function() return "" end)

-- Services ------------------------------------------------------------------------

define("event", function(...) return app("events"):dispatch(...) end)

define("cache", function(key, default)
    local repository = app("cache")
    if key == nil then return repository end
    return repository:get(key, default)
end)

define("logger", function(message, context)
    local log = app("log")
    if message == nil then return log end
    return log:debug(message, context)
end)

define("info", function(message, context) return app("log"):info(message, context) end)

define("report", function(exception) app("exceptions"):reportException(exception) end)

-- Debugging -----------------------------------------------------------------------

local function export(v)
    if type(v) == "table" then
        local ok, encoded = pcall(Json.encode, v, true)
        if ok then return encoded end
    end
    return tostring(v)
end

define("dump", function(...)
    local args = table.pack(...)
    for i = 1, args.n do io.stderr:write(export(args[i]), "\n") end
    return ...
end)

define("dd", function(...)
    dump(...)
    os.exit(1)
end)

return true
