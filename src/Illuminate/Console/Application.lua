--- Illuminate\Console\Application — a.k.a. Artisan.

local class = require("Illuminate.Support.class")
local Arr = require("Illuminate.Support.Arr")

-- Command context -------------------------------------------------------------------

local Command = class("Command")

local colors = {
    info = "\27[32m", error = "\27[97;41m", warn = "\27[33m", comment = "\27[33m",
    question = "\27[30;46m", muted = "\27[90m", bold = "\27[1m", reset = "\27[0m",
}

function Command:__construct(artisan, definition, arguments, options)
    self.artisan, self.app, self.definition = artisan, artisan.app, definition
    self.arguments, self.options = arguments, options
end

function Command:argument(key, default)
    if type(key) == "string" then
        for index, name in ipairs(self.definition.arguments or {}) do
            if name == key then key = index end
        end
    end
    local value = self.arguments[key]
    if value == nil then return default end
    return value
end

function Command:option(key, default)
    local value = self.options[key]
    if value == nil then return default end
    return value
end

function Command:style(text, style)
    if not self.artisan.colors or not colors[style] then return text end
    return colors[style] .. text .. colors.reset
end

function Command:write(text) self.artisan.writer(text) end
function Command:line(text) self:write((text or "") .. "\n") end
function Command:newLine(count) self:write(("\n"):rep(count or 1)) end
function Command:info(text) self:line(self:style(text, "info")) end
function Command:comment(text) self:line(self:style(text, "comment")) end
function Command:warn(text) self:line(self:style(text, "warn")) end
function Command:error(text) self:line(self:style(" " .. text .. " ", "error")) end
function Command:muted(text) self:line(self:style(text, "muted")) end

--- Laravel-style "   INFO  Message." component line.
function Command:alert(label, text, style)
    self:newLine()
    self:line("  " .. self:style(" " .. label .. " ", style or "question") .. " " .. text)
    self:newLine()
end

--- "name ......... value" rows, as seen in `artisan about`.
function Command:twoColumn(left, right, width)
    width = width or 72
    local dots = math.max(3, width - #tostring(left) - #tostring(right) - 2)
    self:line(("  %s %s %s"):format(left, self:style(("."):rep(dots), "muted"), right))
end

function Command:table(headers, rows)
    local widths = {}
    for i, header in ipairs(headers) do widths[i] = #tostring(header) end
    for _, row in ipairs(rows) do
        for i = 1, #headers do widths[i] = math.max(widths[i], #tostring(row[i] == nil and "" or row[i])) end
    end
    local function border()
        local parts = {}
        for i, width in ipairs(widths) do parts[i] = ("-"):rep(width + 2) end
        return "+" .. table.concat(parts, "+") .. "+"
    end
    local function format(row)
        local parts = {}
        for i, width in ipairs(widths) do
            local cell = tostring(row[i] == nil and "" or row[i])
            parts[i] = " " .. cell .. (" "):rep(width - #cell) .. " "
        end
        return "|" .. table.concat(parts, "|") .. "|"
    end
    self:line(border())
    self:line(format(headers))
    self:line(border())
    for _, row in ipairs(rows) do self:line(format(row)) end
    self:line(border())
end

function Command:call(name, arguments) return self.artisan:call(name, arguments) end

-- Application -------------------------------------------------------------------------

local Artisan = class("Artisan")

Artisan.Command = Command

function Artisan:__construct(app)
    self.app = app
    self.commands = {}
    self.writer = function(text)
        io.write(text)
        io.flush()
    end
    self.colors = os.getenv("NO_COLOR") == nil and os.getenv("TERM") ~= nil and os.getenv("TERM") ~= "dumb"

    -- Bind early so routes/console.lua can use the Artisan facade.
    app:instance("artisan", self)

    require("Illuminate.Console.Commands")(self)

    local files = app.routeFiles or {}
    if files.commands then
        local chunk = loadfile(app:basePath(files.commands))
        if chunk then chunk(self) end
    end
end

--- Parse "mail:send {user} {--queue}" into a name and argument names.
local function parseSignature(signature)
    local name = signature:match("^(%S+)")
    local arguments = {}
    for token in signature:gmatch("{([^}]+)}") do
        if token:sub(1, 2) ~= "--" then
            arguments[#arguments + 1] = (token:gsub("[%?%*]$", ""):gsub("=.*$", ""):gsub("%s*:.*$", ""))
        end
    end
    return name, arguments
end

--- Register a command: artisan:register({ name = "...", description = "...", handle = function(command) end })
function Artisan:register(definition)
    self.commands[definition.name] = definition
    return definition
end

--- Closure commands, as in routes/console.lua:
---   Artisan.command("inspire", function(command) ... end):purpose("Display an inspiring quote")
function Artisan:command(signature, callback)
    local name, arguments = parseSignature(signature)
    local definition = self:register({ name = name, arguments = arguments, handle = callback, description = "" })
    function definition:purpose(description)
        self.description = description
        return self
    end
    definition.describe = definition.purpose
    return definition
end

function Artisan:has(name) return self.commands[name] ~= nil end

function Artisan:all()
    local names = Arr.keys(self.commands)
    local out = {}
    for i, name in ipairs(names) do out[i] = self.commands[name] end
    return out
end

local function parseArguments(argv)
    local arguments, options = {}, {}
    for _, token in ipairs(argv) do
        local key, value = token:match("^%-%-([%w%-_]+)=(.*)$")
        if key then
            options[key] = value
        elseif token:match("^%-%-[%w%-_]+$") then
            options[token:sub(3)] = true
        elseif token:match("^%-%a+$") then
            for flag in token:sub(2):gmatch("%a") do options[flag] = true end
        else
            arguments[#arguments + 1] = token
        end
    end
    return arguments, options
end

--- Run a command by name. `parameters` is a list of raw CLI tokens, or a table
--- mixing positional arguments with option keys: { "User", ["--migration"] = true }.
function Artisan:call(name, parameters)
    local definition = self.commands[name]
    if not definition then
        local suggestions = {}
        for candidate in pairs(self.commands) do
            if candidate:find(name, 1, true) then suggestions[#suggestions + 1] = candidate end
        end
        table.sort(suggestions)
        local message = ('Command "%s" is not defined.'):format(name)
        if #suggestions > 0 then
            message = message .. "\n\n  Did you mean one of these?\n      " .. table.concat(suggestions, "\n      ")
        end
        Command.new(self, {}, {}, {}):alert("ERROR", message, "error")
        return 1
    end

    local tokens = {}
    for key, value in pairs(parameters or {}) do
        if type(key) == "number" then
            tokens[key] = tostring(value)
        end
    end
    local arguments, options = parseArguments(tokens)
    for key, value in pairs(parameters or {}) do
        if type(key) == "string" then options[key:gsub("^%-%-", "")] = value end
    end

    local command = Command.new(self, definition, arguments, options)
    local ok, result = xpcall(definition.handle, function(err)
        if type(err) == "table" then return tostring(err.message or err) end
        return tostring(err)
    end, command)
    if not ok then
        command:alert("ERROR", result, "error")
        return 1
    end
    if type(result) == "number" then return result end
    return result == false and 1 or 0
end

--- Entry point for the `artisan` script.
function Artisan:run(argv)
    local name = argv[1] or "list"
    if name == "--version" or name == "-V" then
        self.writer(("Laravel Framework %s\n"):format(self.app:version()))
        return 0
    end
    if name == "--help" or name == "-h" then name = "list" end
    local rest = {}
    for i = 2, #argv do rest[#rest + 1] = argv[i] end
    return self:call(name, rest)
end

--- Capture output of a command (used by tests).
function Artisan:output(name, parameters)
    local buffer, writer, colors = {}, self.writer, self.colors
    self.writer = function(text) buffer[#buffer + 1] = text end
    self.colors = false
    local code = self:call(name, parameters)
    self.writer, self.colors = writer, colors
    return table.concat(buffer), code
end

return Artisan
