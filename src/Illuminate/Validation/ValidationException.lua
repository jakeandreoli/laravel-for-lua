--- Illuminate\Validation\ValidationException

local class = require("Illuminate.Support.class")

local ValidationException = class("ValidationException")

function ValidationException:__construct(validator)
    self.validator = validator
    self.status = 422
    self.message = validator:errors():first() or "The given data was invalid."
    local extra = validator:errors():count() - 1
    if extra > 0 then
        self.message = ("%s (and %d more error%s)"):format(self.message, extra, extra == 1 and "" or "s")
    end
end

function ValidationException:errors() return self.validator:errors():toArray() end
function ValidationException:getMessage() return self.message end
function ValidationException:__tostring() return "ValidationException: " .. self.message end

return ValidationException
