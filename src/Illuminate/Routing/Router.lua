--- Illuminate\Routing\Router

local class = require("Illuminate.Support.class")
local Arr = require("Illuminate.Support.Arr")
local Str = require("Illuminate.Support.Str")
local Route = require("Illuminate.Routing.Route")
local Pipeline = require("Illuminate.Pipeline.Pipeline")
local Response = require("Illuminate.Http.Response")
local HttpException = require("Illuminate.Http.HttpException")

local Router = class("Router")

function Router:__construct(container, events)
    self.container = container
    self.events = events
    self.routes = {}
    self.namedRoutes = {}
    self.groupStack = {}
    self.middlewareAliases = {}
    self.middlewareGroups = {}
    self.binders = {}
end

-- Registration --------------------------------------------------------------

local function joinUri(prefix, uri)
    local joined = Str.trim(prefix or ""):gsub("/+$", "") .. "/" .. uri:gsub("^/+", "")
    return "/" .. joined:gsub("^/+", ""):gsub("/+$", "")
end

function Router:currentGroup()
    return self.groupStack[#self.groupStack] or {}
end

function Router:addRoute(methods, uri, action)
    local group = self:currentGroup()

    if group.controller and type(action) == "string" and not action:find("@", 1, true) then
        action = { group.controller, action }
    end

    local route = Route.new(methods, joinUri(group.prefix, uri), action)
    route.router = self
    route.namePrefix = group.as
    route:middleware(group.middleware or {})
    for name, pattern in pairs(group.where or {}) do route:where(name, pattern) end
    for name in pairs(group.withoutMiddleware or {}) do route:withoutMiddleware(name) end

    self.routes[#self.routes + 1] = route
    return route
end

function Router:get(uri, action) return self:addRoute({ "GET", "HEAD" }, uri, action) end
function Router:post(uri, action) return self:addRoute({ "POST" }, uri, action) end
function Router:put(uri, action) return self:addRoute({ "PUT" }, uri, action) end
function Router:patch(uri, action) return self:addRoute({ "PATCH" }, uri, action) end
function Router:delete(uri, action) return self:addRoute({ "DELETE" }, uri, action) end
function Router:options(uri, action) return self:addRoute({ "OPTIONS" }, uri, action) end

function Router:any(uri, action)
    return self:addRoute({ "GET", "HEAD", "POST", "PUT", "PATCH", "DELETE", "OPTIONS" }, uri, action)
end

function Router:match(methods, uri, action)
    local upper = {}
    for i, method in ipairs(methods) do upper[i] = method:upper() end
    return self:addRoute(upper, uri, action)
end

function Router:fallback(action)
    local route = self:addRoute({ "GET", "HEAD" }, "{fallbackPlaceholder}", action)
    route.isFallback = true
    return route
end

function Router:redirect(uri, destination, status)
    return self:any(uri, function()
        return Response.redirect(destination, status or 302)
    end)
end

function Router:permanentRedirect(uri, destination)
    return self:redirect(uri, destination, 301)
end

function Router:view(uri, view, data)
    return self:get(uri, function()
        return self.container:make("view"):make(view, data or {})
    end)
end

--- Router:group({ prefix = "admin", middleware = { "auth" }, as = "admin." }, function(router) ... end)
function Router:group(attributes, callback)
    local parent = self:currentGroup()
    local merged = {
        prefix = attributes.prefix and joinUri(parent.prefix, attributes.prefix) or parent.prefix,
        as = (parent.as or "") .. (attributes.as or ""),
        controller = attributes.controller or parent.controller,
        middleware = Arr.merge(parent.middleware or {}, Arr.wrap(attributes.middleware)),
        where = Arr.merge(parent.where or {}, attributes.where or {}),
        withoutMiddleware = Arr.copy(parent.withoutMiddleware or {}),
    }
    for _, name in ipairs(Arr.wrap(attributes.withoutMiddleware)) do
        merged.withoutMiddleware[name] = true
    end
    if merged.as == "" then merged.as = nil end

    self.groupStack[#self.groupStack + 1] = merged
    local ok, err
    if type(callback) == "string" then
        ok, err = pcall(function()
            local chunk = assert(loadfile(callback))
            chunk(self)
        end)
    else
        ok, err = pcall(callback, self)
    end
    self.groupStack[#self.groupStack] = nil
    if not ok then error(err, 0) end
    return self
end

-- Fluent group helpers: Router:prefix("api"):middleware("api"):group(fn)
local Registrar = class("RouteRegistrar")

function Registrar:__construct(router, attributes)
    self.router, self.attributes = router, attributes or {}
end

for _, attribute in ipairs({ "prefix", "controller" }) do
    Registrar[attribute] = function(self, value)
        self.attributes[attribute] = value
        return self
    end
    Router[attribute] = function(self, value)
        return Registrar.new(self, { [attribute] = value })
    end
end

function Registrar:name(value)
    self.attributes.as = value
    return self
end

function Registrar:middleware(...)
    self.attributes.middleware = Arr.merge(self.attributes.middleware or {}, Arr.flatten({ ... }))
    return self
end

function Registrar:group(callback) return self.router:group(self.attributes, callback) end

function Router:name(value) return Registrar.new(self, { as = value }) end
function Router:middleware(...) return Registrar.new(self):middleware(...) end

local resourceActions = {
    { "index", "GET", "" }, { "create", "GET", "/create" }, { "store", "POST", "" },
    { "show", "GET", "/{%s}" }, { "edit", "GET", "/{%s}/edit" },
    { "update", "PUT", "/{%s}" }, { "destroy", "DELETE", "/{%s}" },
}

--- Router:resource("photos", PhotoController, { only = { "index", "show" } })
function Router:resource(name, controller, options)
    options = options or {}
    local base = name:gsub("%.", "/")
    local parameter = (options.parameters and options.parameters[name])
        or Str.singular(Str.afterLast(name, "/")):gsub("%-", "_")
    local routes = {}

    for _, definition in ipairs(resourceActions) do
        local action, method, suffix = definition[1], definition[2], definition[3]
        local allowed = (not options.only or Arr.contains(options.only, action))
            and not (options.except and Arr.contains(options.except, action))
        if allowed then
            local uri = base .. suffix:format(parameter)
            local methods = method == "GET" and { "GET", "HEAD" }
                or (action == "update" and { "PUT", "PATCH" } or { method })
            routes[action] = self:addRoute(methods, uri, { controller, action })
                :name((options.as or name:gsub("/", ".")) .. "." .. action)
        end
    end
    return routes
end

function Router:apiResource(name, controller, options)
    options = options or {}
    options.except = Arr.merge(options.except or {}, { "create", "edit" })
    return self:resource(name, controller, options)
end

-- Middleware ----------------------------------------------------------------

function Router:aliasMiddleware(name, middleware)
    self.middlewareAliases[name] = middleware
    return self
end

function Router:middlewareGroup(name, middleware)
    self.middlewareGroups[name] = middleware
    return self
end

function Router:resolveMiddleware(list, excluded, out)
    out = out or {}
    for _, middleware in ipairs(list) do
        if not (excluded and excluded[middleware]) then
            if type(middleware) == "string" then
                local name, parameters = middleware:match("^([^:]+):?(.*)$")
                if self.middlewareGroups[name] then
                    self:resolveMiddleware(self.middlewareGroups[name], excluded, out)
                elseif self.middlewareAliases[name] then
                    local target = self.middlewareAliases[name]
                    if type(target) == "string" and parameters ~= "" then
                        target = target .. ":" .. parameters
                    elseif parameters ~= "" then
                        local inner, args = target, Str.split(parameters, ",")
                        target = function(request, next)
                            if type(inner) == "function" then
                                return inner(request, next, table.unpack(args))
                            end
                            local object = type(inner.new) == "function" and inner.new() or inner
                            return object:handle(request, next, table.unpack(args))
                        end
                    end
                    out[#out + 1] = target
                else
                    out[#out + 1] = middleware
                end
            else
                out[#out + 1] = middleware
            end
        end
    end
    return out
end

-- Bindings ------------------------------------------------------------------

function Router:bind(parameter, resolver)
    self.binders[parameter] = resolver
end

--- Route model binding: Router:model("user", User)
function Router:model(parameter, model)
    self:bind(parameter, function(value)
        local found = model.find(value)
        if not found then
            error(HttpException.new(404, ("No query results for model [%s] %s"):format(
                model.__name or "Model", tostring(value))), 0)
        end
        return found
    end)
end

-- Dispatch ------------------------------------------------------------------

function Router:findRoute(request)
    local path, method = request:getPathInfo(), request:method()
    local allowed, fallback = {}, nil

    for _, route in ipairs(self.routes) do
        local parameters = route:matchPath(path)
        if parameters then
            if route.isFallback then
                fallback = fallback or route
            elseif route:allowsMethod(method) then
                return route, parameters
            else
                for _, m in ipairs(route.methods) do allowed[m] = true end
            end
        end
    end

    if next(allowed) then
        local methods = Arr.keys(allowed)
        error(HttpException.new(405, ("The %s method is not supported for route %s. Supported methods: %s.")
            :format(method, request:path(), table.concat(methods, ", ")),
            { Allow = table.concat(methods, ", ") }), 0)
    end
    if fallback then return fallback, {} end
    error(HttpException.new(404, ("The route %s could not be found."):format(request:path())), 0)
end

function Router:callAction(route, request, parameters)
    local args = { request }
    for _, name in ipairs(route.parameterNames) do
        local value = parameters[name]
        if value ~= nil and self.binders[name] then
            value = self.binders[name](value, route)
            parameters[name] = value
        end
        if not route.isFallback then args[#args + 1] = value end
    end

    local action = route.action
    if type(action) == "function" then
        return action(table.unpack(args, 1, #route.parameterNames + 1))
    end

    local controller, method
    if type(action) == "string" then
        controller, method = action:match("^(.-)@(.+)$")
        controller = controller or action
    else
        controller, method = action[1], action[2]
    end
    method = method or "__invoke"

    if type(controller) == "string" or type(controller.new) == "function" then
        controller = self.container:make(controller)
    end
    if type(controller[method]) ~= "function" then
        error(("Method [%s] does not exist on controller [%s]."):format(method, route:actionName()), 0)
    end
    return controller[method](controller, table.unpack(args, 1, #route.parameterNames + 1))
end

function Router:dispatch(request)
    local route, parameters = self:findRoute(request)
    request:setRoute(route, parameters)
    self.currentRoute = route

    if self.events then self.events:dispatch("router.matched", { route, request }) end

    local middleware = self:resolveMiddleware(route.middlewareList, route.excludedMiddleware)

    return Pipeline.new(self.container)
        :send(request)
        :through(middleware)
        :then_(function(req)
            return Response.from(self:callAction(route, req, parameters))
        end)
end

function Router:getRoutes() return self.routes end
function Router:current() return self.currentRoute end
function Router:has(name) return self.namedRoutes[name] ~= nil end
function Router:getByName(name) return self.namedRoutes[name] end

return Router
