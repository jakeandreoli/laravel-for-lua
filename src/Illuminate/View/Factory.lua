--- Illuminate\View\Factory (and the View it produces).

local class = require("Illuminate.Support.class")
local Arr = require("Illuminate.Support.Arr")
local Str = require("Illuminate.Support.Str")
local Json = require("Illuminate.Support.Json")
local BladeCompiler = require("Illuminate.View.BladeCompiler")

local View = class("View")

function View:__construct(factory, name, data)
    self.factory, self.name, self.data = factory, name, data or {}
end

function View:with(key, value)
    if type(key) == "table" then
        for k, v in pairs(key) do self.data[k] = v end
    else
        self.data[key] = value
    end
    return self
end

function View:getData() return self.data end
function View:getName() return self.name end
function View:render() return self.factory:render(self.name, self.data) end
function View:__tostring() return self:render() end

local Factory = class("ViewFactory")

Factory.View = View

function Factory:__construct(paths)
    self.paths = Arr.wrap(paths)
    self.shared = {}
    self.compiled = {}
    self.compiler = BladeCompiler.new()
    self.extensions = { ".blade.lua", ".lua.html", ".html" }
end

function Factory:addLocation(path) self.paths[#self.paths + 1] = path end

function Factory:share(key, value)
    if type(key) == "table" then
        for k, v in pairs(key) do self.shared[k] = v end
    else
        self.shared[key] = value
    end
end

function Factory:find(name)
    local relative = name:gsub("%.", "/")
    for _, base in ipairs(self.paths) do
        for _, extension in ipairs(self.extensions) do
            local path = base .. "/" .. relative .. extension
            local file = io.open(path, "r")
            if file then
                file:close()
                return path
            end
        end
    end
    return nil
end

function Factory:exists(name) return self:find(name) ~= nil end

function Factory:make(name, data)
    if not self:exists(name) then
        error(("View [%s] not found."):format(name), 0)
    end
    return View.new(self, name, data)
end

function Factory:first(names, data)
    for _, name in ipairs(names) do
        if self:exists(name) then return self:make(name, data) end
    end
    error("None of the views in the given array exist.", 0)
end

local function isEmpty(value)
    if value == nil or value == false or value == "" or value == 0 then return true end
    if type(value) == "table" then
        if type(value.isEmpty) == "function" then return value:isEmpty() end
        return next(value) == nil
    end
    return false
end

local function items(value)
    if value == nil then return {} end
    if type(value) == "table" and type(value.all) == "function" and value.items then
        return value.items
    end
    return value
end

local function sortedPairs(t)
    local keys = Arr.keys(t)
    local i = 0
    return function()
        i = i + 1
        if keys[i] ~= nil then return keys[i], t[keys[i]] end
    end
end

local function classList(definitions)
    local out = {}
    for _, key in ipairs(Arr.keys(definitions)) do
        local value = definitions[key]
        if type(key) == "number" then
            out[#out + 1] = value
        elseif value then
            out[#out + 1] = key
        end
    end
    return 'class="' .. Str.e(table.concat(out, " ")) .. '"'
end

function Factory:compile(template, chunkName)
    local source = self.compiler:compileString(template)
    return source, chunkName
end

--- Evaluate a compiled template with the given data.
function Factory:evaluate(source, chunkName, data, context)
    local shared = self.shared
    local env = setmetatable({}, {
        __index = function(_, key)
            local value = data[key]
            if value ~= nil then return value end
            value = shared[key]
            if value ~= nil then return value end
            return _G[key]
        end,
    })

    local chunk, err = load(source, "@" .. chunkName, "t", env)
    if not chunk then
        error(("Blade compile error in [%s]: %s"):format(chunkName, err), 0)
    end

    local function include(name, extra)
        local merged = Arr.copy(data)
        for k, v in pairs(extra or {}) do merged[k] = v end
        return self:render(name, merged)
    end

    local output = chunk(
        context,
        Str.e,
        function(value) return value == nil and "" or tostring(value) end,
        items,
        sortedPairs,
        isEmpty,
        include,
        function(name, extra) return self:exists(name) and include(name, extra) or "" end,
        function(name, default)
            local section = context.sections[name]
            if section == nil then return default == nil and "" or tostring(default) end
            return section
        end,
        function(name, content)
            -- The child renders first, so the first definition wins.
            if context.sections[name] == nil then context.sections[name] = tostring(content) end
        end,
        function(value, pretty) return Json.encode(value, pretty) end,
        classList
    )

    if context.extends then
        local parent = context.extends
        context.extends = nil
        return self:render(parent, data, context)
    end
    return output
end

function Factory:render(name, data, context)
    local path = self:find(name)
    if not path then error(("View [%s] not found."):format(name), 0) end

    if not self.compiled[path] then
        local file = assert(io.open(path, "r"))
        self.compiled[path] = self:compile(file:read("a"), path)
        file:close()
    end

    return self:evaluate(self.compiled[path], path, data or {}, context or { sections = {} })
end

--- Render a Blade string directly: Blade.render("Hello, {{ name }}", { name = "Taylor" })
function Factory:renderString(template, data)
    return self:evaluate(self.compiler:compileString(template), "blade-string", data or {}, { sections = {} })
end

function Factory:flushCache() self.compiled = {} end

return Factory
