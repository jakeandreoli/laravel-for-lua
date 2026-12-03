--- Illuminate\Routing\Controller: a base class that does almost nothing,
--- faithfully ported.

local class = require("Illuminate.Support.class")

local Controller = class("Controller")

function Controller:callAction(method, parameters)
    return self[method](self, table.unpack(parameters))
end

return Controller
