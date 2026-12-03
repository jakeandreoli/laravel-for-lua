--- A Pest-flavoured test runner, because of course the port has opinions
--- about testing too.
--
--   describe("Str", function()
--       it("makes slugs", function()
--           expect(Str.slug("Hello World")):toBe("hello-world")
--       end)
--   end)

local class = require("Illuminate.Support.class")
local Json = require("Illuminate.Support.Json")
local Request = require("Illuminate.Http.Request")

local function deepEqual(a, b)
    if a == b then return true end
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    for k, v in pairs(a) do
        if not deepEqual(v, b[k]) then return false end
    end
    for k in pairs(b) do
        if a[k] == nil then return false end
    end
    return true
end

local function show(value)
    if type(value) == "string" then return ("%q"):format(value) end
    if type(value) == "table" then
        local ok, encoded = pcall(Json.encode, value)
        if ok then return encoded end
    end
    return tostring(value)
end

-- Expectations ------------------------------------------------------------------------

local Expectation = {}

local matchers = {}

function matchers.toBe(actual, expected)
    return actual == expected, ("expected %s to be %s"):format(show(actual), show(expected))
end
function matchers.toEqual(actual, expected)
    return deepEqual(actual, expected), ("expected %s to equal %s"):format(show(actual), show(expected))
end
function matchers.toBeTrue(actual) return actual == true, ("expected %s to be true"):format(show(actual)) end
function matchers.toBeFalse(actual) return actual == false, ("expected %s to be false"):format(show(actual)) end
function matchers.toBeTruthy(actual) return not not actual, ("expected %s to be truthy"):format(show(actual)) end
function matchers.toBeFalsy(actual) return not actual, ("expected %s to be falsy"):format(show(actual)) end
function matchers.toBeNil(actual) return actual == nil, ("expected %s to be nil"):format(show(actual)) end
function matchers.toBeType(actual, expected)
    return type(actual) == expected, ("expected %s to be of type %s"):format(show(actual), expected)
end
function matchers.toBeGreaterThan(actual, expected)
    return actual > expected, ("expected %s to be greater than %s"):format(show(actual), show(expected))
end
function matchers.toBeLessThan(actual, expected)
    return actual < expected, ("expected %s to be less than %s"):format(show(actual), show(expected))
end
function matchers.toContain(actual, expected)
    local found = false
    if type(actual) == "string" then
        found = actual:find(expected, 1, true) ~= nil
    elseif type(actual) == "table" then
        for _, item in pairs(actual.items or actual) do
            if deepEqual(item, expected) then found = true end
        end
    end
    return found, ("expected %s to contain %s"):format(show(actual), show(expected))
end
function matchers.toMatch(actual, pattern)
    return type(actual) == "string" and actual:match(pattern) ~= nil,
        ("expected %s to match pattern %s"):format(show(actual), show(pattern))
end
function matchers.toHaveCount(actual, expected)
    local count = (type(actual) == "table" and type(actual.count) == "function") and actual:count() or #actual
    return count == expected, ("expected count %s to be %s"):format(show(count), show(expected))
end
function matchers.toHaveKey(actual, key)
    return type(actual) == "table" and actual[key] ~= nil, ("expected %s to have key %s"):format(show(actual), show(key))
end
function matchers.toBeInstanceOf(actual, klass)
    local ok = type(actual) == "table" and (actual.class == klass
        or (type(actual.instanceOf) == "function" and actual:instanceOf(klass)))
    return ok, ("expected value to be an instance of %s"):format(tostring(klass and klass.__name))
end
function matchers.toThrow(actual, expected)
    local ok, err = pcall(actual)
    if ok then return false, "expected function to throw, but it did not" end
    if expected then
        local message = type(err) == "table" and tostring(err.message or err) or tostring(err)
        return message:find(expected, 1, true) ~= nil,
            ("expected error %s to contain %s"):format(show(message), show(expected))
    end
    return true, "expected function not to throw"
end

Expectation.__index = function(self, key)
    if key == "not_" or key == "never" then
        return setmetatable({ actual = rawget(self, "actual"), negated = not rawget(self, "negated") }, Expectation)
    end
    local matcher = matchers[key]
    if not matcher then error(("Unknown expectation [%s]."):format(tostring(key)), 2) end
    return function(expectation, ...)
        local pass, message = matcher(rawget(expectation, "actual"), ...)
        if rawget(expectation, "negated") then pass, message = not pass, "not: " .. message end
        if not pass then error({ assertion = true, message = message, trace = debug.traceback("", 2) }, 0) end
        return expectation
    end
end

local function expect(actual)
    return setmetatable({ actual = actual, negated = false }, Expectation)
end

-- HTTP testing ------------------------------------------------------------------------

local TestResponse = class("TestResponse")

function TestResponse:__construct(response) self.response = response end

local function assert_(condition, message)
    if not condition then error({ assertion = true, message = message, trace = debug.traceback("", 3) }, 0) end
end

function TestResponse:status() return self.response:getStatusCode() end
function TestResponse:content() return self.response:getContent() end
function TestResponse:json(key)
    local data = self.response:json()
    if key then return require("Illuminate.Support.Arr").get(data, key) end
    return data
end
function TestResponse:header(name) return self.response:getHeader(name) end

function TestResponse:assertStatus(status)
    local detail = ""
    if self.response.exception and self:status() >= 500 then
        local e = self.response.exception
        detail = " (" .. tostring(type(e) == "table" and e.message or e) .. ")"
    end
    assert_(self:status() == status, ("expected status %d but received %d%s"):format(status, self:status(), detail))
    return self
end
function TestResponse:assertOk() return self:assertStatus(200) end
function TestResponse:assertCreated() return self:assertStatus(201) end
function TestResponse:assertNoContent() return self:assertStatus(204) end
function TestResponse:assertNotFound() return self:assertStatus(404) end
function TestResponse:assertForbidden() return self:assertStatus(403) end
function TestResponse:assertUnauthorized() return self:assertStatus(401) end
function TestResponse:assertUnprocessable() return self:assertStatus(422) end
function TestResponse:assertSuccessful()
    assert_(self.response:isSuccessful(), ("expected a successful status but received %d"):format(self:status()))
    return self
end
function TestResponse:assertRedirect(location)
    assert_(self.response:isRedirect(), ("expected a redirect but received %d"):format(self:status()))
    if location then
        local actual = self:header("Location") or ""
        assert_(actual == location or actual:sub(-#location) == location,
            ("expected redirect to %s but got %s"):format(location, actual))
    end
    return self
end
function TestResponse:assertSee(text)
    assert_(self:content():find(text, 1, true) ~= nil, ("expected response to contain %q"):format(text))
    return self
end
function TestResponse:assertDontSee(text)
    assert_(self:content():find(text, 1, true) == nil, ("expected response not to contain %q"):format(text))
    return self
end
function TestResponse:assertHeader(name, value)
    local actual = self:header(name)
    assert_(actual ~= nil, ("expected header [%s] to be present"):format(name))
    if value then assert_(actual == value, ("expected header [%s] to be %q, got %q"):format(name, value, actual)) end
    return self
end

local function subset(expected, actual)
    if type(expected) ~= "table" then return expected == actual end
    if type(actual) ~= "table" then return false end
    for key, value in pairs(expected) do
        if not subset(value, actual[key]) then return false end
    end
    return true
end

function TestResponse:assertJson(expected)
    local actual = self:json()
    assert_(subset(expected, actual), ("expected JSON %s to contain %s"):format(show(actual), show(expected)))
    return self
end
function TestResponse:assertExactJson(expected)
    local actual = self:json()
    assert_(deepEqual(expected, actual), ("expected JSON %s to equal %s"):format(show(actual), show(expected)))
    return self
end
function TestResponse:assertJsonPath(path, expected)
    local actual = self:json(path)
    assert_(deepEqual(actual, expected), ("expected JSON path [%s] to be %s, got %s"):format(path, show(expected), show(actual)))
    return self
end
function TestResponse:assertJsonCount(count, path)
    local actual = self:json(path)
    assert_(type(actual) == "table" and #actual == count,
        ("expected JSON count %d, got %s"):format(count, type(actual) == "table" and #actual or "non-array"))
    return self
end
function TestResponse:assertJsonValidationErrors(keys)
    local errors = self:json("errors") or {}
    for _, key in ipairs(type(keys) == "table" and keys or { keys }) do
        assert_(errors[key] ~= nil, ("expected a validation error for [%s]"):format(key))
    end
    return self
end

--- Build HTTP verbs that dispatch straight into the application kernel.
local function http(app)
    local client = { headers = {} }
    function client.withHeaders(headers)
        for k, v in pairs(headers) do client.headers[k] = v end
        return client
    end
    local function call(method, uri, data, headers)
        local merged = {}
        for k, v in pairs(client.headers) do merged[k] = v end
        for k, v in pairs(headers or {}) do merged[k] = v end
        return TestResponse.new(app:handle(Request.create(uri, method, data, merged)))
    end
    for _, method in ipairs({ "get", "post", "put", "patch", "delete" }) do
        client[method] = function(uri, data, headers) return call(method, uri, data, headers) end
        client[method .. "Json"] = function(uri, data, headers)
            headers = headers or {}
            headers.Accept = "application/json"
            return call(method, uri, data, headers)
        end
    end
    return client
end

-- Runner ----------------------------------------------------------------------------

local Runner = class("TestRunner")

Runner.expect = expect
Runner.http = http
Runner.TestResponse = TestResponse

function Runner:__construct(options)
    options = options or {}
    self.writer = options.writer or function(text) io.write(text) end
    self.colors = options.colors ~= false
    self.filter = options.filter
    self.root = { name = "", tests = {}, children = {}, before = {}, after = {} }
    self.current = self.root
    self.passed, self.failed, self.skipped = 0, 0, 0
    self.failures = {}
end

function Runner:paint(text, code)
    if not self.colors then return text end
    return "\27[" .. code .. "m" .. text .. "\27[0m"
end

--- The DSL exposed to test files.
function Runner:environment(extra)
    local runner = self
    local env = {
        expect = expect,
        describe = function(name, body)
            local suite = { name = name, tests = {}, children = {}, before = {}, after = {}, parent = runner.current }
            table.insert(runner.current.children, suite)
            runner.current = suite
            body()
            runner.current = suite.parent
        end,
        it = function(name, body)
            table.insert(runner.current.tests, { name = "it " .. name, body = body })
        end,
        test = function(name, body)
            table.insert(runner.current.tests, { name = name, body = body })
        end,
        skip = function(name)
            table.insert(runner.current.tests, { name = name, skipped = true })
        end,
        beforeEach = function(body) table.insert(runner.current.before, body) end,
        afterEach = function(body) table.insert(runner.current.after, body) end,
    }
    env.xit = env.skip
    for key, value in pairs(extra or {}) do env[key] = value end
    return setmetatable(env, { __index = _G })
end

function Runner:loadFile(path, extra)
    local chunk, err = loadfile(path, "t", self:environment(extra))
    if not chunk then error(err, 0) end
    local suite = { name = path, tests = {}, children = {}, before = {}, after = {}, parent = self.root }
    table.insert(self.root.children, suite)
    self.current = suite
    chunk()
    self.current = self.root
end

local function hooks(suite, kind, out)
    out = out or {}
    if suite.parent then hooks(suite.parent, kind, out) end
    for _, hook in ipairs(suite[kind]) do out[#out + 1] = hook end
    return out
end

function Runner:runSuite(suite, depth)
    local printed = false
    local function header()
        if not printed and suite.name ~= "" then
            self.writer("\n" .. ("  "):rep(depth) .. self:paint(suite.name, "1") .. "\n")
            printed = true
        end
    end

    for _, case in ipairs(suite.tests) do
        local label = suite.name .. " " .. case.name
        if not self.filter or label:find(self.filter, 1, true) then
            header()
            local indent = ("  "):rep(depth + 1)
            if case.skipped then
                self.skipped = self.skipped + 1
                self.writer(indent .. self:paint("- ", "33") .. self:paint(case.name, "90") .. "\n")
            else
                local started = os.clock()
                local ok, err = xpcall(function()
                    for _, hook in ipairs(hooks(suite, "before")) do hook() end
                    case.body()
                    for _, hook in ipairs(hooks(suite, "after")) do hook() end
                end, function(e)
                    if type(e) == "table" and e.assertion then return e end
                    local message = type(e) == "table" and tostring(e.message or e) or tostring(e)
                    return { message = message, trace = debug.traceback("", 2) }
                end)
                local elapsed = (os.clock() - started) * 1000
                if ok then
                    self.passed = self.passed + 1
                    self.writer(indent .. self:paint("✓ ", "32") .. self:paint(case.name, "90")
                        .. self:paint((" %.2fms"):format(elapsed), "90") .. "\n")
                else
                    self.failed = self.failed + 1
                    self.failures[#self.failures + 1] = { name = label, error = err }
                    self.writer(indent .. self:paint("⨯ ", "31") .. case.name .. "\n")
                end
            end
        end
    end

    for _, child in ipairs(suite.children) do
        if #child.tests > 0 or #child.children > 0 then
            if not self.filter then header() end
            self:runSuite(child, suite.name == "" and depth or depth + 1)
        end
    end
end

function Runner:run()
    local started = os.clock()
    self:runSuite(self.root, 0)

    for _, failure in ipairs(self.failures) do
        self.writer("\n  " .. self:paint(" FAILED ", "97;41") .. " " .. failure.name .. "\n")
        self.writer("  " .. self:paint(tostring(failure.error.message), "31") .. "\n")
        local shown = 0
        for line in tostring(failure.error.trace or ""):gmatch("[^\n]+") do
            if not line:find("Testing/Runner.lua", 1, true) and not line:find("stack traceback", 1, true)
                and not line:find("[C]:", 1, true) and shown < 4 then
                self.writer("  " .. self:paint(line:gsub("^%s+", "  at "), "90") .. "\n")
                shown = shown + 1
            end
        end
    end

    local parts = {}
    if self.failed > 0 then parts[#parts + 1] = self:paint(self.failed .. " failed", "31;1") end
    if self.skipped > 0 then parts[#parts + 1] = self:paint(self.skipped .. " skipped", "33;1") end
    parts[#parts + 1] = self:paint(self.passed .. " passed", "32;1")
    self.writer(("\n  Tests:    %s\n  Duration: %.2fs\n\n"):format(table.concat(parts, ", "), os.clock() - started))

    return self.failed == 0
end

return Runner
