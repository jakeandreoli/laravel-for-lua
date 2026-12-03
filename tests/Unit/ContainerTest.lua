local Container = require("Illuminate.Container.Container")
local Dispatcher = require("Illuminate.Events.Dispatcher")
local Pipeline = require("Illuminate.Pipeline.Pipeline")
local Config = require("Illuminate.Config.Repository")
local class = require("Illuminate.Support.class")

describe("Container", function()
    local container

    beforeEach(function() container = Container.new() end)

    it("resolves bindings fresh each time", function()
        container:bind("thing", function() return {} end)
        expect(container:make("thing")).not_:toBe(container:make("thing"))
    end)

    it("shares singletons", function()
        container:singleton("thing", function() return {} end)
        expect(container:make("thing")):toBe(container:make("thing"))
    end)

    it("stores instances and aliases", function()
        local object = { id = 1 }
        container:instance("object", object)
        container:alias("object", "alias")
        expect(container:make("alias")):toBe(object)
        expect(container:bound("alias")):toBeTrue()
        expect(container:bound("nope")):toBeFalse()
    end)

    it("injects declared dependencies into classes", function()
        local Mailer = class("Mailer")
        function Mailer:__construct(config, name) self.config, self.name = config, name end
        Mailer.inject = { "config" }

        container:instance("config", { driver = "smtp" })
        local mailer = container:make(Mailer, { "primary" })

        expect(mailer.config.driver):toBe("smtp")
        expect(mailer.name):toBe("primary")
    end)

    it("passes itself and parameters to factories", function()
        container:bind("greeting", function(app, parameters)
            return (parameters[1] or "Hello") .. " from " .. tostring(app == container)
        end)
        expect(container:make("greeting", { "Hi" })):toBe("Hi from true")
    end)

    it("extends resolved services", function()
        container:singleton("counter", function() return { value = 1 } end)
        container:extend("counter", function(counter)
            counter.value = counter.value + 1
            return counter
        end)
        expect(container:make("counter").value):toBe(2)
    end)

    it("fires resolving callbacks", function()
        local seen
        container:bind("thing", function() return { ok = true } end)
        container:resolving("thing", function(object) seen = object end)
        container:make("thing")
        expect(seen.ok):toBeTrue()
    end)

    it("detects circular dependencies", function()
        container:bind("a", function(app) return app:make("b") end)
        container:bind("b", function(app) return app:make("a") end)
        expect(function() container:make("a") end):toThrow("Circular dependency")
    end)

    it("fails clearly on unknown classes", function()
        expect(function() container:make("Does.Not.Exist") end):toThrow("does not exist")
    end)

    it("calls object methods", function()
        local object = { greet = function(_, name) return "Hi " .. name end }
        expect(container:call({ object, "greet" }, { "Taylor" })):toBe("Hi Taylor")
    end)
end)

describe("Config", function()
    it("gets and sets nested values", function()
        local config = Config.new({ app = { name = "Laravel" } })
        expect(config:get("app.name")):toBe("Laravel")
        expect(config:get("app.missing", "fallback")):toBe("fallback")
        config:set("database.default", "sqlite")
        expect(config:get("database.default")):toBe("sqlite")
        expect(config:has("database.default")):toBeTrue()
    end)

    it("returns false values rather than the default", function()
        local config = Config.new({ app = { debug = false } })
        expect(config:get("app.debug", true)):toBeFalse()
    end)
end)

describe("Events", function()
    it("dispatches to listeners with payloads", function()
        local events = Dispatcher.new()
        local received
        events:listen("user.created", function(name, id) received = name .. id end)
        events:dispatch("user.created", { "taylor", 1 })
        expect(received):toBe("taylor1")
    end)

    it("supports wildcard listeners", function()
        local events = Dispatcher.new()
        local names = {}
        events:listen("user.*", function(event) names[#names + 1] = event end)
        events:dispatch("user.created")
        events:dispatch("user.deleted")
        events:dispatch("post.created")
        expect(names):toEqual({ "user.created", "user.deleted" })
        expect(events:hasListeners("user.x")):toBeTrue()
        expect(events:hasListeners("post.x")):toBeFalse()
    end)

    it("halts propagation when a listener returns false", function()
        local events = Dispatcher.new()
        local calls = 0
        events:listen("e", function() calls = calls + 1; return false end)
        events:listen("e", function() calls = calls + 1 end)
        events:dispatch("e")
        expect(calls):toBe(1)
    end)

    it("dispatches event objects", function()
        local events = Dispatcher.new()
        local OrderShipped = class("OrderShipped")
        function OrderShipped:__construct(id) self.id = id end
        local shipped
        events:listen("OrderShipped", function(event) shipped = event.id end)
        events:dispatch(OrderShipped.new(42))
        expect(shipped):toBe(42)
    end)
end)

describe("Pipeline", function()
    it("sends a passable through pipes in order", function()
        local result = Pipeline.new()
            :send("a")
            :through({
                function(value, next) return next(value .. "b") end,
                function(value, next) return next(value .. "c") .. "!" end,
            })
            :then_(function(value) return value .. "d" end)
        expect(result):toBe("abcd!")
    end)

    it("lets a pipe short-circuit", function()
        local reached = false
        local result = Pipeline.new():send(1):through({
            function() return "stopped" end,
            function(value, next) reached = true; return next(value) end,
        }):thenReturn()
        expect(result):toBe("stopped")
        expect(reached):toBeFalse()
    end)

    it("resolves string pipes from the container with parameters", function()
        local container = Container.new()
        container:bind("role", function()
            return { handle = function(_, value, next, role) return next(value .. ":" .. role) end }
        end)
        expect(Pipeline.new(container):send("user"):through({ "role:admin" }):thenReturn()):toBe("user:admin")
    end)
end)
