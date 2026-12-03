local Container = require("Illuminate.Container.Container")
local Router = require("Illuminate.Routing.Router")
local UrlGenerator = require("Illuminate.Routing.UrlGenerator")
local Request = require("Illuminate.Http.Request")
local Response = require("Illuminate.Http.Response")
local class = require("Illuminate.Support.class")

local function status(router, method, uri)
    local ok, result = pcall(router.dispatch, router, Request.create(uri, method))
    if ok then return result:getStatusCode(), result end
    return result.status, result
end

describe("Router", function()
    local router

    beforeEach(function() router = Router.new(Container.new()) end)

    it("dispatches closures and normalizes return values", function()
        router:get("/", function() return "home" end)
        router:get("/json", function() return { ok = true } end)
        router:get("/empty", function() end)

        expect(router:dispatch(Request.create("/")):getContent()):toBe("home")
        local json = router:dispatch(Request.create("/json"))
        expect(json:getHeader("Content-Type")):toBe("application/json")
        expect(json:json()):toEqual({ ok = true })
        expect(router:dispatch(Request.create("/empty")):getContent()):toBe("")
    end)

    it("passes the request and route parameters in order", function()
        router:get("/users/{user}/posts/{post}", function(request, user, post)
            return request:method() .. ":" .. user .. ":" .. post
        end)
        expect(router:dispatch(Request.create("/users/7/posts/hello")):getContent()):toBe("GET:7:hello")
    end)

    it("supports optional parameters", function()
        router:get("/hello/{name?}", function(_, name) return name or "World" end)
        expect(router:dispatch(Request.create("/hello")):getContent()):toBe("World")
        expect(router:dispatch(Request.create("/hello/Lua")):getContent()):toBe("Lua")
    end)

    it("decodes url-encoded parameters", function()
        router:get("/tags/{tag}", function(_, tag) return tag end)
        expect(router:dispatch(Request.create("/tags/c%2B%2B%20rocks")):getContent()):toBe("c++ rocks")
    end)

    it("applies parameter constraints", function()
        router:get("/users/{id}", function(_, id) return "user " .. id end):whereNumber("id")
        router:get("/users/{name}", function(_, name) return "name " .. name end)
        expect(router:dispatch(Request.create("/users/12")):getContent()):toBe("user 12")
        expect(router:dispatch(Request.create("/users/taylor")):getContent()):toBe("name taylor")
    end)

    it("returns 404 and 405", function()
        router:post("/only-post", function() return "ok" end)
        expect((status(router, "GET", "/missing"))):toBe(404)
        local code, exception = status(router, "GET", "/only-post")
        expect(code):toBe(405)
        expect(exception.headers.Allow):toBe("POST")
    end)

    it("answers HEAD for GET routes and spoofs methods", function()
        router:get("/page", function() return "body" end)
        router:put("/thing", function() return "updated" end)
        expect((status(router, "HEAD", "/page"))):toBe(200)
        local request = Request.create("/thing", "POST", { _method = "PUT" })
        expect(router:dispatch(request):getContent()):toBe("updated")
    end)

    it("uses fallback routes", function()
        router:fallback(function() return Response.new("custom 404", 404) end)
        expect(router:dispatch(Request.create("/anything/at/all")):getContent()):toBe("custom 404")
    end)

    it("groups prefixes, names and middleware", function()
        local log = {}
        router:aliasMiddleware("tag", function(request, next, label)
            log[#log + 1] = label
            return next(request)
        end)
        router:group({ prefix = "admin", as = "admin.", middleware = { "tag:outer" } }, function(r)
            r:get("/users", function() return "users" end):name("users"):middleware("tag:inner")
            r:group({ prefix = "deep" }, function(inner)
                inner:get("/", function() return "deep" end):name("deep")
            end)
        end)

        expect(router:dispatch(Request.create("/admin/users")):getContent()):toBe("users")
        expect(log):toEqual({ "outer", "inner" })
        expect(router:has("admin.users")):toBeTrue()
        expect(router:getByName("admin.deep"):uri()):toBe("/admin/deep")
    end)

    it("supports fluent group registration", function()
        router:prefix("api"):name("api."):group(function(r)
            r:get("/ping", function() return "pong" end):name("ping")
        end)
        expect(router:getByName("api.ping"):uri()):toBe("/api/ping")
    end)

    it("lets middleware short-circuit and modify responses", function()
        router:get("/secret", function() return "secret" end):middleware(function()
            return Response.new("Forbidden", 403)
        end)
        router:get("/wrapped", function() return "inner" end):middleware(function(request, next)
            return next(request):header("X-Wrapped", "yes")
        end)
        expect(router:dispatch(Request.create("/secret")):getStatusCode()):toBe(403)
        expect(router:dispatch(Request.create("/wrapped")):getHeader("X-Wrapped")):toBe("yes")
    end)

    it("expands middleware groups and honours withoutMiddleware", function()
        local calls = 0
        local counter = function(request, next) calls = calls + 1; return next(request) end
        router:aliasMiddleware("count", counter)
        router:middlewareGroup("web", { "count", "count" })
        router:get("/a", function() return "a" end):middleware("web")
        router:get("/b", function() return "b" end):middleware("web"):withoutMiddleware("count")
        router:dispatch(Request.create("/a"))
        expect(calls):toBe(2)
        router:dispatch(Request.create("/b"))
        expect(calls):toBe(2)
    end)

    it("dispatches to controllers", function()
        local PhotoController = class("PhotoController")
        function PhotoController:show(_, id) return "photo " .. id end
        function PhotoController:__invoke() return "invoked" end

        router:get("/photos/{id}", { PhotoController, "show" })
        router:get("/invoke", { PhotoController })
        router:controller(PhotoController):group(function(r) r:get("/grouped/{id}", "show") end)

        expect(router:dispatch(Request.create("/photos/3")):getContent()):toBe("photo 3")
        expect(router:dispatch(Request.create("/invoke")):getContent()):toBe("invoked")
        expect(router:dispatch(Request.create("/grouped/9")):getContent()):toBe("photo 9")
    end)

    it("registers resource routes", function()
        local Controller = class("PostController")
        function Controller:update(_, post) return "updated " .. post end

        router:resource("posts", Controller)
        router:apiResource("comments", Controller, { only = { "index", "store" } })

        expect(router:getByName("posts.edit"):uri()):toBe("/posts/{post}/edit")
        expect(router:has("posts.create")):toBeTrue()
        expect(router:has("comments.index")):toBeTrue()
        expect(router:has("comments.show")):toBeFalse()
        expect(router:dispatch(Request.create("/posts/5", "PATCH")):getContent()):toBe("updated 5")
    end)

    it("resolves explicit bindings", function()
        router:bind("user", function(value) return { id = tonumber(value) } end)
        router:get("/users/{user}", function(_, user) return "id " .. user.id end)
        expect(router:dispatch(Request.create("/users/5")):getContent()):toBe("id 5")
    end)

    it("generates urls for named routes", function()
        router:get("/users/{user}/posts/{post?}", function() end):name("users.posts")
        router:get("/", function() end):name("home")
        local urls = UrlGenerator.new(router, "https://laravel.test/")

        expect(urls:route("users.posts", { user = 1, post = 2 })):toBe("https://laravel.test/users/1/posts/2")
        expect(urls:route("users.posts", { 1 })):toBe("https://laravel.test/users/1/posts")
        expect(urls:route("users.posts", { user = 1, page = 3 }, false)):toBe("/users/1/posts?page=3")
        expect(urls:route("home")):toBe("https://laravel.test")
        expect(urls:to("/about")):toBe("https://laravel.test/about")
        expect(function() urls:route("users.posts") end):toThrow("Missing required parameter [user]")
        expect(function() urls:route("nope") end):toThrow("Route [nope] not defined.")
    end)
end)

describe("Request", function()
    it("parses query strings, including arrays", function()
        local request = Request.create("/search?q=lua+rocks&tags[]=a&tags[]=b&filter[status]=open&n=5")
        expect(request:query("q")):toBe("lua rocks")
        expect(request:input("tags")):toEqual({ "a", "b" })
        expect(request:input("filter.status")):toBe("open")
        expect(request:integer("n")):toBe(5)
        expect(request:path()):toBe("search")
        expect(request:fullUrl()):toContain("/search?q=lua+rocks")
    end)

    it("parses json and form bodies", function()
        local json = Request.new({ method = "POST", uri = "/", body = '{"name":"Taylor","meta":{"ai":true}}',
            headers = { ["Content-Type"] = "application/json" } })
        expect(json:input("name")):toBe("Taylor")
        expect(json:input("meta.ai")):toBeTrue()
        expect(json:isJson()):toBeTrue()

        local form = Request.new({ method = "POST", uri = "/?page=2", body = "name=Jess&active=on",
            headers = { ["Content-Type"] = "application/x-www-form-urlencoded" } })
        expect(form:all()):toEqual({ name = "Jess", active = "on", page = "2" })
        expect(form:boolean("active")):toBeTrue()
        expect(form:only("name")):toEqual({ name = "Jess" })
        expect(form:except("name", "page")):toEqual({ active = "on" })
    end)

    it("reads headers case-insensitively", function()
        local request = Request.create("/", "GET", nil, {
            Authorization = "Bearer token-123", Accept = "application/json", Cookie = "a=1; b=two",
        })
        expect(request:header("authorization")):toBe("Bearer token-123")
        expect(request:bearerToken()):toBe("token-123")
        expect(request:wantsJson()):toBeTrue()
        expect(request:cookie("b")):toBe("two")
        expect(request:has("missing")):toBeFalse()
        expect(request:is("admin/*")):toBeFalse()
    end)
end)

describe("Response", function()
    it("serializes tables as json", function()
        local response = Response.new({ a = 1 }, 201)
        expect(response:getContent()):toBe('{"a":1}')
        expect(response:getStatusCode()):toBe(201)
        expect(response:getHeader("content-type")):toBe("application/json")
    end)

    it("builds redirects and raw http messages", function()
        local redirect = Response.redirect("/login")
        expect(redirect:isRedirect()):toBeTrue()
        expect(redirect:getHeader("Location")):toBe("/login")

        local raw = Response.new("hi"):cookie("session", "abc", 60):toHttp()
        expect(raw):toContain("HTTP/1.1 200 OK\r\n")
        expect(raw):toContain("Content-Length: 2\r\n")
        expect(raw):toContain("Set-Cookie: session=abc; Path=/; Max-Age=3600; HttpOnly; SameSite=Lax")
        expect(raw):toMatch("\r\n\r\nhi$")
    end)
end)
