--- Illuminate\Database\Query\Expression: a raw SQL fragment (DB.raw).

local class = require("Illuminate.Support.class")

local Expression = class("Expression")

function Expression:__construct(value) self.value = value end
function Expression:getValue() return self.value end
function Expression:__tostring() return tostring(self.value) end

function Expression.is(value)
    return type(value) == "table" and rawget(value, "value") ~= nil and getmetatable(value) == Expression
end

return Expression
