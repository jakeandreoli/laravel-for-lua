local Route = require("Illuminate.Support.Facades").Route

Route.get("/", function()
    return view("welcome", {
        version = app():version(),
        lua = _VERSION,
        quote = require("Illuminate.Foundation.Inspiring").quote(),
        features = {
            ["Routing"] = "ported",
            ["Eloquent"] = "ported",
            ["Blade"] = "ported",
            ["Artisan"] = "ported",
            ["Maintenance"] = "not ported",
        },
    })
end):name("home")

Route.get("/hello/{name?}", function(_, name)
    return "Hello, " .. e(name or "World") .. "!"
end):name("hello")

Route.get("/shrimp", function()
    abort(418, "No.")
end):name("shrimp")
