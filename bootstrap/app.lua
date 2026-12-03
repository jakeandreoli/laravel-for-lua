local base = ... or "."

assert(loadfile(base .. "/bootstrap/autoload.lua"))(base)

local Application = require("Illuminate.Foundation.Application")

return Application.configure(base)
    :withRouting({
        web = "routes/web.lua",
        api = "routes/api.lua",
        commands = "routes/console.lua",
        health = "/up",
    })
    :withMiddleware(function(middleware)
        middleware:alias({
            ["log.requests"] = "App.Http.Middleware.LogRequests",
        })
    end)
    :withExceptions(function(exceptions)
        --
    end)
    :create()
