local Route = require("Illuminate.Support.Facades").Route

Route.get("/ping", function()
    return { pong = true, framework = "Laravel", language = "Lua", regrets = "several" }
end):name("api.ping")

Route.apiResource("posts", "App.Http.Controllers.PostController")

Route.post("/ai", function(request)
    local validated = request:validate({ prompt = "required|string|max:1000" })

    return app("ai"):prompt(validated.prompt)
end):name("api.ai")
