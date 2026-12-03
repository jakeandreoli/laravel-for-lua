--- Illuminate\Support\ServiceProvider

local class = require("Illuminate.Support.class")

local ServiceProvider = class("ServiceProvider")

function ServiceProvider:__construct(app) self.app = app end
function ServiceProvider:register() end
function ServiceProvider:boot() end

return ServiceProvider
