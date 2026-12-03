local BaseController = require("Illuminate.Routing.Controller")

--- The abstract base controller every Laravel app has and nobody edits.
local Controller = BaseController.extend("Controller")

return Controller
