--- Illuminate\Http\Request

local class = require("Illuminate.Support.class")
local Arr = require("Illuminate.Support.Arr")
local Str = require("Illuminate.Support.Str")
local Json = require("Illuminate.Support.Json")

local Request = class("Request")

local function urldecode(s)
    return (s:gsub("+", " "):gsub("%%(%x%x)", function(hex) return string.char(tonumber(hex, 16)) end))
end

local function urlencode(s)
    return (tostring(s):gsub("[^%w%-_%.~]", function(c) return ("%%%02X"):format(c:byte()) end))
end

--- Parse "a=1&b[]=2&c[d]=3" into a nested table.
local function parseQuery(query)
    local out = {}
    for pair in (query or ""):gmatch("[^&]+") do
        local key, value = pair:match("^([^=]*)=?(.*)$")
        key, value = urldecode(key), urldecode(value)
        local base, rest = key:match("^([^%[]+)(.*)$")
        if base and rest ~= "" then
            local current = out
            local keys = { base }
            for inner in rest:gmatch("%[([^%]]*)%]") do keys[#keys + 1] = inner end
            for i = 1, #keys - 1 do
                local k = tonumber(keys[i]) or keys[i]
                if type(current[k]) ~= "table" then current[k] = {} end
                current = current[k]
            end
            local last = keys[#keys]
            if last == "" then
                current[#current + 1] = value
            else
                current[tonumber(last) or last] = value
            end
        elseif key ~= "" then
            out[key] = value
        end
    end
    return out
end

Request.parseQuery = parseQuery
Request.urlencode = urlencode
Request.urldecode = urldecode

function Request:__construct(options)
    options = options or {}
    local uri = options.uri or "/"
    local path, queryString = uri:match("^([^?]*)%??(.*)$")

    self.server = options.server or {}
    self.headers = {}
    for name, value in pairs(options.headers or {}) do
        self.headers[name:lower()] = value
    end
    self.body = options.body or ""
    self.queryString = queryString
    self.queryParams = parseQuery(queryString)
    self.cookies = options.cookies or {}
    self.attributes = {}
    self.routeParameters = {}
    self.pathInfo = "/" .. Str.trim(path):gsub("^/+", ""):gsub("/+$", "")

    for pair in (self.headers["cookie"] or ""):gmatch("[^;]+") do
        local k, v = pair:match("^%s*([^=]+)=(.*)$")
        if k then self.cookies[k] = urldecode(v) end
    end

    self.request = options.input or {}
    local contentType = self.headers["content-type"] or ""
    if self.body ~= "" and not options.input then
        if contentType:find("json", 1, true) then
            local ok, decoded = pcall(Json.decode, self.body)
            self.request = (ok and type(decoded) == "table") and decoded or {}
        elseif contentType:find("x-www-form-urlencoded", 1, true) then
            self.request = parseQuery(self.body)
        end
    end

    self.realMethod = (options.method or "GET"):upper()
    self.httpMethod = self.realMethod
    if self.realMethod == "POST" then
        local spoofed = self.request._method or self.headers["x-http-method-override"]
        if spoofed then self.httpMethod = tostring(spoofed):upper() end
    end
end

--- Request.create("/users?page=2", "POST", { name = "Taylor" }, { Accept = "application/json" })
function Request.create(uri, method, parameters, headers, body)
    method = (method or "GET"):upper()
    local options = { uri = uri, method = method, headers = headers or {}, body = body }
    if parameters and next(parameters) ~= nil then
        if method == "GET" or method == "HEAD" then
            local parts = {}
            for k, v in pairs(parameters) do
                parts[#parts + 1] = urlencode(k) .. "=" .. urlencode(v)
            end
            table.sort(parts)
            options.uri = uri .. (uri:find("?", 1, true) and "&" or "?") .. table.concat(parts, "&")
        else
            options.input = parameters
        end
    end
    return Request.new(options)
end

function Request:method() return self.httpMethod end
function Request:isMethod(method) return self.httpMethod == method:upper() end
function Request:path() return self.pathInfo == "/" and "/" or self.pathInfo:sub(2) end
function Request:getPathInfo() return self.pathInfo end

function Request:root()
    local host = self.headers["host"] or "localhost"
    return (self.server.scheme or "http") .. "://" .. host
end

function Request:url() return self:root() .. (self.pathInfo == "/" and "" or self.pathInfo) end

function Request:fullUrl()
    return self:url() .. (self.queryString ~= "" and "?" .. self.queryString or "")
end

function Request:is(...)
    for _, pattern in ipairs({ ... }) do
        if Str.is(pattern, self:path()) then return true end
    end
    return false
end

function Request:all()
    local out = Arr.copy(self.queryParams)
    for k, v in pairs(self.request) do out[k] = v end
    return out
end

function Request:input(key, default)
    if key == nil then return self:all() end
    local value = Arr.get(self.request, key)
    if value == nil then value = Arr.get(self.queryParams, key) end
    if value == nil then return default end
    return value
end

function Request:query(key, default)
    if key == nil then return self.queryParams end
    local value = Arr.get(self.queryParams, key)
    if value == nil then return default end
    return value
end

function Request:post(key, default)
    if key == nil then return self.request end
    local value = Arr.get(self.request, key)
    if value == nil then return default end
    return value
end

function Request:has(...)
    for _, key in ipairs(Arr.flatten({ ... })) do
        if self:input(key) == nil then return false end
    end
    return true
end

function Request:filled(key)
    local value = self:input(key)
    return value ~= nil and value ~= ""
end

function Request:missing(key) return not self:has(key) end

function Request:only(...)
    local out = {}
    for _, key in ipairs(Arr.flatten({ ... })) do
        local value = self:input(key)
        if value ~= nil then Arr.set(out, key, value) end
    end
    return out
end

function Request:except(...)
    return Arr.except(self:all(), Arr.flatten({ ... }))
end

function Request:boolean(key, default)
    local value = self:input(key, default)
    return value == true or value == 1 or value == "1" or value == "true"
        or value == "on" or value == "yes"
end

function Request:integer(key, default)
    return math.tointeger(tonumber(self:input(key))) or default or 0
end

function Request:string(key, default)
    return tostring(self:input(key, default or ""))
end

function Request:merge(input)
    for k, v in pairs(input) do self.request[k] = v end
    return self
end

function Request:header(key, default)
    if key == nil then return self.headers end
    local value = self.headers[key:lower()]
    if value == nil then return default end
    return value
end

function Request:hasHeader(key) return self.headers[key:lower()] ~= nil end

function Request:bearerToken()
    local header = self:header("Authorization", "")
    return header:match("^[Bb]earer%s+(.+)$")
end

function Request:cookie(key, default)
    local value = self.cookies[key]
    if value == nil then return default end
    return value
end

function Request:ip()
    return self.headers["x-forwarded-for"] and self.headers["x-forwarded-for"]:match("^[^,]+")
        or self.server.remote_addr or "127.0.0.1"
end

function Request:userAgent() return self:header("User-Agent") end
function Request:getContent() return self.body end

function Request:json(key, default)
    return key and self:post(key, default) or self.request
end

function Request:isJson()
    return (self:header("Content-Type", "")):find("json", 1, true) ~= nil
end

function Request:ajax() return self:header("X-Requested-With") == "XMLHttpRequest" end

function Request:wantsJson()
    return (self:header("Accept", "")):find("json", 1, true) ~= nil
end

function Request:expectsJson()
    return self:wantsJson() or self:ajax() or self:isJson()
end

function Request:route(parameter, default)
    if parameter == nil then return self.currentRoute end
    local value = self.routeParameters[parameter]
    if value == nil then return default end
    return value
end

function Request:setRoute(route, parameters)
    self.currentRoute = route
    self.routeParameters = parameters or {}
end

function Request:routeIs(...)
    local name = self.currentRoute and self.currentRoute:getName()
    if not name then return false end
    for _, pattern in ipairs({ ... }) do
        if Str.is(pattern, name) then return true end
    end
    return false
end

--- Validate the request input; raises a ValidationException on failure.
function Request:validate(rules, messages)
    local Validator = require("Illuminate.Validation.Validator")
    return Validator.make(self:all(), rules, messages):validate()
end

return Request
