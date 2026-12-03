--- Illuminate\Http\Response (plus JsonResponse and RedirectResponse, because
--- one file is easier than three and nobody is watching).

local class = require("Illuminate.Support.class")
local Json = require("Illuminate.Support.Json")
local HttpException = require("Illuminate.Http.HttpException")

local Response = class("Response")

function Response:__construct(content, status, headers)
    self.statusCode = status or 200
    self.headers = {}
    self.cookies = {}
    for name, value in pairs(headers or {}) do self:header(name, value) end
    self:setContent(content)
end

local function canonical(name)
    return (name:lower():gsub("^%l", string.upper):gsub("%-%l", string.upper))
end

function Response:setContent(content)
    if content == nil then content = "" end
    self.original = content
    if type(content) == "table" then
        if type(content.render) == "function" then
            content = content:render()
        else
            if type(content.toArray) == "function" then content = content:toArray() end
            content = Json.encode(content)
            self:header("Content-Type", "application/json")
        end
    end
    self.content = tostring(content)
    return self
end

function Response:getContent() return self.content end
function Response:getStatusCode() return self.statusCode end
function Response:status() return self.statusCode end

function Response:setStatusCode(status)
    self.statusCode = status
    return self
end

function Response:header(name, value)
    self.headers[canonical(name)] = tostring(value)
    return self
end

function Response:withHeaders(headers)
    for name, value in pairs(headers) do self:header(name, value) end
    return self
end

function Response:getHeader(name) return self.headers[canonical(name)] end

function Response:cookie(name, value, minutes, options)
    options = options or {}
    local cookie = ("%s=%s; Path=%s"):format(name, value, options.path or "/")
    if minutes then cookie = cookie .. "; Max-Age=" .. math.floor(minutes * 60) end
    if options.httpOnly ~= false then cookie = cookie .. "; HttpOnly" end
    if options.secure then cookie = cookie .. "; Secure" end
    cookie = cookie .. "; SameSite=" .. (options.sameSite or "Lax")
    self.cookies[#self.cookies + 1] = cookie
    return self
end

function Response:isSuccessful() return self.statusCode >= 200 and self.statusCode < 300 end
function Response:isRedirect() return self.statusCode >= 300 and self.statusCode < 400 end
function Response:isOk() return self.statusCode == 200 end
function Response:isNotFound() return self.statusCode == 404 end

--- Decode a JSON body back to a table (handy in tests).
function Response:json() return Json.decode(self.content) end

function Response:statusText()
    return HttpException.statusTexts[self.statusCode] or "Unknown"
end

--- Serialize to a raw HTTP/1.1 message.
function Response:toHttp()
    if not self.headers["Content-Type"] then
        self.headers["Content-Type"] = "text/html; charset=UTF-8"
    end
    local lines = { ("HTTP/1.1 %d %s"):format(self.statusCode, self:statusText()) }
    local names = {}
    for name in pairs(self.headers) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        lines[#lines + 1] = name .. ": " .. self.headers[name]
    end
    for _, cookie in ipairs(self.cookies) do
        lines[#lines + 1] = "Set-Cookie: " .. cookie
    end
    lines[#lines + 1] = "Content-Length: " .. #self.content
    lines[#lines + 1] = "Connection: close"
    return table.concat(lines, "\r\n") .. "\r\n\r\n" .. self.content
end

-- Factories -----------------------------------------------------------------

function Response.make(content, status, headers)
    return Response.new(content, status, headers)
end

function Response.json_(data, status, headers)
    local response = Response.new("", status or 200, headers)
    if type(data) == "table" and type(data.toArray) == "function" then data = data:toArray() end
    response.original = data
    response.content = Json.encode(data)
    return response:header("Content-Type", "application/json")
end

function Response.noContent(status, headers)
    return Response.new("", status or 204, headers)
end

function Response.redirect(to, status, headers)
    local response = Response.new("", status or 302, headers)
    response.targetUrl = to
    return response:header("Location", to)
end

--- Normalize whatever a route returned into a Response.
function Response.from(value)
    if type(value) == "table" and value.class == Response then return value end
    if type(value) == "table" and type(value.toResponse) == "function" then
        return Response.from(value:toResponse())
    end
    return Response.new(value)
end

return Response
