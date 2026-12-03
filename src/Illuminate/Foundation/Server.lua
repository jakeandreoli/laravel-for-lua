--- The `artisan serve` development server.
--
-- A single-threaded, blocking HTTP/1.1 server built on LuaSocket. It is for
-- development only. (So is PHP's built-in server, and that never stopped anyone.)

local class = require("Illuminate.Support.class")
local Request = require("Illuminate.Http.Request")
local Response = require("Illuminate.Http.Response")
local Filesystem = require("Illuminate.Filesystem.Filesystem")

local Server = class("Server")

local mimeTypes = {
    html = "text/html; charset=UTF-8", css = "text/css", js = "text/javascript",
    json = "application/json", svg = "image/svg+xml", png = "image/png", jpg = "image/jpeg",
    jpeg = "image/jpeg", gif = "image/gif", ico = "image/x-icon", txt = "text/plain",
    webp = "image/webp", woff2 = "font/woff2", map = "application/json",
}

function Server:__construct(app, host, port)
    self.app, self.host, self.port = app, host or "127.0.0.1", tonumber(port) or 8000
end

--- Read one HTTP request from a client socket. Returns a Request or nil.
function Server:readRequest(client)
    local line = client:receive("*l")
    if not line then return nil end
    local method, uri = line:match("^(%u+)%s+(%S+)%s+HTTP/%d%.%d$")
    if not method then return nil end

    local headers = {}
    while true do
        local header = client:receive("*l")
        if not header or header == "" then break end
        local name, value = header:match("^([^:]+):%s*(.*)$")
        if name then headers[name] = value end
    end

    local body = ""
    local length
    for name, value in pairs(headers) do
        if name:lower() == "content-length" then length = tonumber(value) end
    end
    if length and length > 0 then body = client:receive(length) or "" end

    return Request.new({
        method = method, uri = uri, headers = headers, body = body,
        server = { remote_addr = client:getpeername() },
    })
end

function Server:staticFile(request)
    if request:method() ~= "GET" and request:method() ~= "HEAD" then return nil end
    local path = request:getPathInfo()
    if path == "/" or path:find("..", 1, true) then return nil end
    local file = self.app:publicPath(path:sub(2))
    if Filesystem.isDirectory(file) or not Filesystem.exists(file) then return nil end
    local extension = (path:match("%.(%w+)$") or ""):lower()
    return Response.new(Filesystem.get(file), 200, {
        ["Content-Type"] = mimeTypes[extension] or "application/octet-stream",
    })
end

function Server:respond(request)
    return self:staticFile(request) or self.app:handle(request)
end

function Server:start(output)
    local ok, socket = pcall(require, "socket")
    if not ok then
        error("The development server requires LuaSocket (luarocks install luasocket).", 0)
    end
    local server, err = socket.bind(self.host, self.port)
    if not server then
        error(("Failed to listen on %s:%d (%s)."):format(self.host, self.port, tostring(err)), 0)
    end
    output = output or print
    output(("   INFO  Server running on [http://%s:%d].\n"):format(self.host, self.port))
    output("  Press Ctrl+C to stop the server\n")

    while true do
        local client = server:accept()
        if client then
            client:settimeout(5)
            local handled, problem = pcall(function()
                local request = self:readRequest(client)
                if not request then return end
                local started = socket.gettime()
                local response = self:respond(request)
                client:send(response:toHttp())
                output(("  %s  %s %s %s %d  %.2fms"):format(os.date("%Y-%m-%d %H:%M:%S"),
                    request:method(), request:getPathInfo(), ("."):rep(math.max(3, 50 - #request:getPathInfo())),
                    response:getStatusCode(), (socket.gettime() - started) * 1000))
            end)
            if not handled then output("  ERROR  " .. tostring(problem)) end
            client:close()
        end
    end
end

return Server
