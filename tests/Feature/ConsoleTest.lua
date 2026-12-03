local Artisan = require("Illuminate.Support.Facades").Artisan
local Filesystem = require("Illuminate.Filesystem.Filesystem")
local Cache = require("Illuminate.Cache.Repository")
local Env = require("Illuminate.Support.Env")

local function run(name, parameters)
    return app:make("artisan"):output(name, parameters)
end

describe("Artisan", function()
    it("lists commands", function()
        local output, code = run("list")
        expect(code):toBe(0)
        expect(output):toContain("make:model")
        expect(output):toContain("migrate:fresh")
        expect(output):toContain("Estimate your distance from a Lamborghini")
    end)

    it("reports unknown commands with suggestions", function()
        local output, code = run("migrat")
        expect(code):toBe(1)
        expect(output):toContain('Command "migrat" is not defined.')
        expect(output):toContain("migrate:status")
    end)

    it("lists routes", function()
        local output = run("route:list")
        expect(output):toContain("api/posts/{post}")
        expect(output):toContain("posts.destroy")
        expect(output):toContain("PostController@destroy")
    end)

    it("runs closure commands with arguments and options", function()
        Artisan.command("greet {name} {--shout}", function(command)
            local greeting = "Hello " .. command:argument("name")
            command:line(command:option("shout") and greeting:upper() or greeting)
        end):purpose("Greet someone")

        expect((run("greet", { "Taylor" }))):toBe("Hello Taylor\n")
        expect((run("greet", { "Taylor", "--shout" }))):toBe("HELLO TAYLOR\n")
    end)

    it("turns command errors into a non-zero exit code", function()
        Artisan.command("explode", function() error("kaboom") end)
        local output, code = run("explode")
        expect(code):toBe(1)
        expect(output):toContain("kaboom")
    end)

    it("migrates and reports status", function()
        refreshDatabase()
        local output = run("migrate:status")
        expect(output):toContain("0001_01_01_000000_create_users_table")
        expect(output):toContain("[1] Ran")
        expect((run("migrate"))):toContain("Nothing to migrate.")
    end)

    it("generates files from stubs", function()
        local path = app:path("Models/Flight.lua")
        os.remove(path)

        local output, code = run("make:model", { "Flight" })
        expect(code):toBe(0)
        expect(output):toContain("Model [app/Models/Flight.lua] created successfully.")
        expect(Filesystem.get(path)):toContain('Model.extend("Flight"')
        expect(loadfile(path)):toBeType("function")
        expect((run("make:model", { "Flight" }))):toContain("Model already exists.")

        os.remove(path)
    end)

    it("is honest about the ai tooling", function()
        expect((run("boost:install"))):toContain("Nothing was installed.")
        local output, code = run("cloud:deploy")
        expect(code):toBe(1)
        expect(output):toContain("This is a Lua application.")
    end)
end)

describe("Cache", function()
    local function behavesLikeACache(cache)
        expect(cache:get("missing", "default")):toBe("default")
        cache:put("key", { nested = { 1, 2 } }, 60)
        expect(cache:get("key")):toEqual({ nested = { 1, 2 } })
        expect(cache:has("key")):toBeTrue()
        expect(cache:add("key", "other")):toBeFalse()

        local calls = 0
        local function compute() calls = calls + 1; return "computed" end
        expect(cache:remember("memo", 60, compute)):toBe("computed")
        expect(cache:remember("memo", 60, compute)):toBe("computed")
        expect(calls):toBe(1)

        expect(cache:increment("hits")):toBe(1)
        expect(cache:increment("hits", 5)):toBe(6)
        expect(cache:pull("key")):toEqual({ nested = { 1, 2 } })
        expect(cache:has("key")):toBeFalse()

        cache:put("expired", "value", -1)
        expect(cache:get("expired")):toBeNil()
        cache:flush()
        expect(cache:has("memo")):toBeFalse()
    end

    it("works with the array store", function()
        behavesLikeACache(Cache.new(Cache.ArrayStore.new()))
    end)

    it("works with the file store", function()
        behavesLikeACache(Cache.new(Cache.FileStore.new(storage_path("framework/cache/testing"))))
    end)

    it("expires entries", function()
        local store = Cache.ArrayStore.new()
        store:put("old", "value", 10)
        store.storage.old.expires = os.time() - 1
        expect(store:get("old")):toBeNil()
    end)
end)

describe("Env", function()
    it("parses dotenv files", function()
        local values = Env.parse('APP_NAME="Laravel for Lua"\n# comment\nAPP_DEBUG=true\nEMPTY=\nKEY=abc=def # trailing\n')
        expect(values.APP_NAME):toBe("Laravel for Lua")
        expect(values.APP_DEBUG):toBe("true")
        expect(values.EMPTY):toBe("")
        expect(values.KEY):toBe("abc=def")
    end)

    it("casts literals and falls back to defaults", function()
        Env.values.TEST_TRUE, Env.values.TEST_NULL = "true", "null"
        expect(env("TEST_TRUE")):toBeTrue()
        expect(env("TEST_NULL", "fallback")):toBe("fallback")
        expect(env("TEST_DEFINITELY_MISSING", 42)):toBe(42)
    end)
end)
