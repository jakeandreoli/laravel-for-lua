local User = require("App.Models.User")

local DatabaseSeeder = {}

--- Seed the application's database.
function DatabaseSeeder:run()
    local user = User.firstOrCreate(
        { email = "test@example.com" },
        { name = "Test User" }
    )

    user:relation("posts"):createMany({
        { title = "Hello from Lua", body = "Array indexes start at 1 here.", published = true },
        { title = "Draft: why we did this", body = "", published = false },
    })
end

return DatabaseSeeder
