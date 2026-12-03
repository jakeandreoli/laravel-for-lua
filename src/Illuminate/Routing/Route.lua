--- Illuminate\Routing\Route

local class = require("Illuminate.Support.class")
local Arr = require("Illuminate.Support.Arr")

local Route = class("Route")

local function splitPath(path)
    local out = {}
    for segment in path:gmatch("[^/]+") do out[#out + 1] = segment end
    return out
end

function Route:__construct(methods, uri, action)
    self.methods = methods
    self.uriPattern = "/" .. uri:gsub("^/+", ""):gsub("/+$", "")
    self.action = action
    self.middlewareList = {}
    self.excludedMiddleware = {}
    self.wheres = {}
    self.defaults = {}
    self.parameterNames = {}
    self.segments = {}

    for _, segment in ipairs(splitPath(self.uriPattern)) do
        local name, optional = segment:match("^{([%w_]+)(%??)}$")
        if name then
            self.segments[#self.segments + 1] = { parameter = name, optional = optional == "?" }
            self.parameterNames[#self.parameterNames + 1] = name
        else
            self.segments[#self.segments + 1] = { literal = segment }
        end
    end
end

function Route:uri() return self.uriPattern end
function Route:getName() return self.routeName end
function Route:getAction() return self.action end

function Route:name(name)
    self.routeName = (self.namePrefix or "") .. name
    if self.router then self.router.namedRoutes[self.routeName] = self end
    return self
end

function Route:named(name) return self.routeName == name end

function Route:middleware(...)
    local args = Arr.flatten({ ... })
    if #args == 0 then return self.middlewareList end
    for _, middleware in ipairs(args) do
        self.middlewareList[#self.middlewareList + 1] = middleware
    end
    return self
end

function Route:withoutMiddleware(...)
    for _, middleware in ipairs(Arr.flatten({ ... })) do
        self.excludedMiddleware[middleware] = true
    end
    return self
end

--- Constrain a parameter with a *Lua pattern* (not a regex; this is Lua).
function Route:where(name, pattern)
    if type(name) == "table" then
        for k, v in pairs(name) do self.wheres[k] = v end
    else
        self.wheres[name] = pattern
    end
    return self
end

function Route:whereNumber(name) return self:where(name, "%d+") end
function Route:whereAlpha(name) return self:where(name, "%a+") end
function Route:whereAlphaNumeric(name) return self:where(name, "%w+") end

function Route:whereUuid(name)
    local h = "%x"
    return self:where(name, h:rep(8) .. "%-" .. h:rep(4) .. "%-" .. h:rep(4) .. "%-" .. h:rep(4) .. "%-" .. h:rep(12))
end

function Route:whereIn(name, values)
    self.whereIns = self.whereIns or {}
    self.whereIns[name] = values
    return self
end

function Route:defaults_(key, value)
    self.defaults[key] = value
    return self
end

--- Match a path; returns a table of parameters or nil.
function Route:matchPath(path)
    if self.isFallback then return {} end
    local parts = splitPath(path)
    if #parts > #self.segments then return nil end
    local parameters = {}
    for i, segment in ipairs(self.segments) do
        local part = parts[i]
        if segment.literal then
            if part ~= segment.literal then return nil end
        elseif part == nil then
            if not segment.optional then return nil end
            parameters[segment.parameter] = self.defaults[segment.parameter]
        else
            part = part:gsub("%%(%x%x)", function(hex) return string.char(tonumber(hex, 16)) end)
            local pattern = self.wheres[segment.parameter]
            if pattern and not part:match("^" .. pattern .. "$") then return nil end
            local allowed = self.whereIns and self.whereIns[segment.parameter]
            if allowed and not Arr.contains(allowed, part) then return nil end
            parameters[segment.parameter] = part
        end
    end
    return parameters
end

function Route:allowsMethod(method)
    if method == "HEAD" and Arr.contains(self.methods, "GET") then return true end
    return Arr.contains(self.methods, method)
end

--- Build this route's URI with the given parameters.
function Route:url(parameters)
    parameters = parameters or {}
    local used, parts, position = {}, {}, 0
    for _, segment in ipairs(self.segments) do
        if segment.literal then
            parts[#parts + 1] = segment.literal
        else
            position = position + 1
            local value = parameters[segment.parameter]
            if value == nil then value = parameters[position] end
            if type(value) == "table" and type(value.getRouteKey) == "function" then
                value = value:getRouteKey()
            end
            if value == nil then
                if not segment.optional then
                    error(("Missing required parameter [%s] for route [%s]."):format(
                        segment.parameter, self.routeName or self.uriPattern), 0)
                end
                break
            end
            used[segment.parameter], used[position] = true, true
            parts[#parts + 1] = tostring(value)
        end
    end
    local query = {}
    for key, value in pairs(parameters) do
        if not used[key] and type(key) == "string" then
            local Request = require("Illuminate.Http.Request")
            query[#query + 1] = Request.urlencode(key) .. "=" .. Request.urlencode(value)
        end
    end
    table.sort(query)
    return "/" .. table.concat(parts, "/") .. (#query > 0 and "?" .. table.concat(query, "&") or "")
end

function Route:actionName()
    local action = self.action
    if type(action) == "string" then return action end
    if type(action) == "table" then
        local controller = action[1]
        if type(controller) == "table" then controller = controller.__name or "Controller" end
        return tostring(controller) .. "@" .. tostring(action[2] or "__invoke")
    end
    return "Closure"
end

return Route
