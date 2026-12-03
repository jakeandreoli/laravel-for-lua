local Artisan = require("Illuminate.Support.Facades").Artisan

Artisan.command("lambo", function(command)
    command:comment("  Calculating distance to Lamborghini...")
    command:line("  You are approximately one (1) acquired SaaS away.")
end):purpose("Estimate your distance from a Lamborghini")
