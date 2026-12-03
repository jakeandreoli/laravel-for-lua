local User = require("App.Models.User")
local Post = require("App.Models.Post")
local Route = require("Illuminate.Support.Facades").Route

describe("Web routes", function()
    it("renders the welcome page", function()
        http.get("/")
            :assertOk()
            :assertSee("Laravel for Lua")
            :assertSee("<b>Maintenance</b> <span>not ported</span>")
            :assertHeader("Content-Type")
    end)

    it("escapes route parameters in output", function()
        http.get("/hello/%3Cscript%3E"):assertOk():assertSee("Hello, &lt;script&gt;!"):assertDontSee("<script>")
        http.get("/hello"):assertSee("Hello, World!")
    end)

    it("exposes the health check", function()
        http.get("/up"):assertOk():assertSee("Application up")
    end)

    it("returns html and json 404s", function()
        http.get("/nope"):assertNotFound():assertSee("Not Found")
        http.getJson("/nope"):assertNotFound():assertJson({ message = "The route nope could not be found." })
    end)

    it("returns 405 with an Allow header", function()
        http.postJson("/up"):assertStatus(405):assertHeader("Allow", "GET, HEAD")
    end)

    it("empties the body of HEAD responses", function()
        local response = app:handle(require("Illuminate.Http.Request").create("/up", "HEAD"))
        expect(response:getStatusCode()):toBe(200)
        expect(response:getContent()):toBe("")
    end)
end)

describe("Error handling", function()
    it("converts abort() into http responses", function()
        Route.get("/_test/teapot", function() abort(418, "Short and stout.") end)
        http.getJson("/_test/teapot"):assertStatus(418):assertJson({ message = "Short and stout." })
    end)

    it("hides exception details unless debugging", function()
        Route.get("/_test/boom", function() error("database password is hunter2") end)

        config({ ["app.debug"] = false })
        http.getJson("/_test/boom"):assertStatus(500):assertExactJson({ message = "Server Error" })
        http.get("/_test/boom"):assertStatus(500):assertDontSee("hunter2")

        config({ ["app.debug"] = true })
        http.getJson("/_test/boom"):assertStatus(500):assertSee("hunter2")
    end)

    it("supports custom exception renderers", function()
        Route.get("/_test/custom", function() error({ teapot = true }) end)
        app:make("exceptions"):render(function(exception)
            if type(exception) == "table" and exception.teapot then
                return response():json({ custom = true }, 418)
            end
        end)
        http.get("/_test/custom"):assertStatus(418):assertJson({ custom = true })
    end)
end)

describe("Posts API", function()
    local user

    beforeEach(function()
        refreshDatabase()
        user = User.create({ name = "Taylor", email = "taylor@laravel.com", password = "secret" })
    end)

    it("lists posts with their author", function()
        Post.create({ user_id = user.id, title = "First", published = true })
        Post.create({ user_id = user.id, title = "Second" })

        http.getJson("/api/posts")
            :assertOk()
            :assertJsonCount(2)
            :assertJsonPath("1.title", "Second")
            :assertJsonPath("1.user.name", "Taylor")
            :assertDontSee("secret")

        http.getJson("/api/posts?published=1"):assertJsonCount(1):assertJsonPath("1.title", "First")
    end)

    it("returns an empty json array when there are no posts", function()
        expect(http.getJson("/api/posts"):assertOk():content()):toBe("[]")
    end)

    it("creates a post", function()
        http.postJson("/api/posts", { user_id = user.id, title = "Hello", body = "World", published = true })
            :assertCreated()
            :assertJson({ id = 1, title = "Hello", published = true })

        expect(Post.count()):toBe(1)
        expect(Post.first().user.email):toBe("taylor@laravel.com")
    end)

    it("validates input", function()
        http.postJson("/api/posts", { title = ("x"):rep(256), user_id = 999 })
            :assertUnprocessable()
            :assertJsonValidationErrors({ "title", "user_id" })
            :assertJsonPath("errors.user_id.1", "The selected user id is invalid.")

        expect(Post.count()):toBe(0)
    end)

    it("redirects back on validation failure for browsers", function()
        http.post("/api/posts", {}, { Referer = "/form" }):assertRedirect("/form")
    end)

    it("shows, updates and deletes a post", function()
        local post = Post.create({ user_id = user.id, title = "Original" })

        http.getJson("/api/posts/" .. post.id):assertOk():assertJson({ title = "Original" })
        http.patchJson("/api/posts/" .. post.id, { title = "Edited" }):assertOk():assertJson({ title = "Edited" })
        http.putJson("/api/posts/" .. post.id, { title = "" }):assertUnprocessable()
        expect(Post.find(post.id).title):toBe("Edited")

        http.deleteJson("/api/posts/" .. post.id):assertNoContent()
        http.getJson("/api/posts/" .. post.id):assertNotFound()
        http.deleteJson("/api/posts/" .. post.id):assertNotFound()
    end)

    it("cascades deletes from users to posts", function()
        Post.create({ user_id = user.id, title = "Doomed" })
        user:delete()
        expect(Post.count()):toBe(0)
    end)
end)

describe("AI SDK", function()
    it("answers deterministically without contacting anything", function()
        local first = http.postJson("/api/ai", { prompt = "Should I rewrite it in Lua?" }):assertOk():json()
        local second = http.postJson("/api/ai", { prompt = "Should I rewrite it in Lua?" }):json()
        expect(first.text):toBe(second.text)
        expect(first.model):toBe("vibes-13-turbo")
        expect(second.usage.billed_tokens):toBeGreaterThan(first.usage.billed_tokens)
    end)

    it("still validates the prompt", function()
        http.postJson("/api/ai", {}):assertUnprocessable():assertJsonValidationErrors("prompt")
    end)
end)

describe("The forbidden route", function()
    it("refuses to discuss it", function()
        http.get("/shrimp"):assertStatus(418):assertSee("We do not discuss"):assertSee("reported to the stapler")
        http.getJson("/shrimp"):assertStatus(418):assertExactJson({ message = "No." })
    end)
end)
