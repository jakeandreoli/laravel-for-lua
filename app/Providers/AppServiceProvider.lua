local ServiceProvider = require("Illuminate.Support.ServiceProvider")

local AppServiceProvider = ServiceProvider.extend("AppServiceProvider")

--- Register any application services.
function AppServiceProvider:register()
    --
end

--- Bootstrap any application services.
function AppServiceProvider:boot()
    --
end

return AppServiceProvider
