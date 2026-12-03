--- Illuminate\Validation\Validator
--
--   local validated = Validator.make(input, {
--       name  = "required|string|max:255",
--       email = { "required", "email", "unique:users,email" },
--   }):validate()
--
-- NOTE: the `regex` rule takes a Lua pattern, because Lua does not have
-- regular expressions and neither do we.

local class = require("Illuminate.Support.class")
local Arr = require("Illuminate.Support.Arr")
local Str = require("Illuminate.Support.Str")
local MessageBag = require("Illuminate.Support.MessageBag")
local ValidationException = require("Illuminate.Validation.ValidationException")

local Validator = class("Validator")

Validator.extensions = {}
Validator.connectionResolver = nil

local function isEmpty(value)
    return value == nil or value == ""
        or (type(value) == "table" and not value.class and next(value) == nil)
end

local function isNumeric(value)
    return type(value) == "number" or (type(value) == "string" and tonumber(value) ~= nil)
end

local function isInteger(value)
    if type(value) == "number" then return math.tointeger(value) ~= nil end
    return type(value) == "string" and value:match("^%-?%d+$") ~= nil
end

--- "Size" depends on type, exactly like Laravel: numbers by value,
--- strings by length, tables by count.
local function sizeOf(self, attribute, value)
    if type(value) == "number" then return value, "numeric" end
    if isNumeric(value) and self:hasRule(attribute, { "numeric", "integer" }) then
        return tonumber(value), "numeric"
    end
    if type(value) == "table" then
        local n = 0
        for _ in pairs(value) do n = n + 1 end
        return n, "array"
    end
    return utf8.len(tostring(value)) or #tostring(value), "string"
end

local function dbCount(table_, column, value, exceptId, idColumn)
    local resolver = Validator.connectionResolver
    if not resolver then error("Validation rules [unique] and [exists] require a database connection.", 0) end
    local query = resolver():table(table_):where(column, value)
    if exceptId and exceptId ~= "NULL" then
        query:where(idColumn or "id", "!=", exceptId)
    end
    return query:count()
end

local rules = {}

function rules.required(_, _, value) return not isEmpty(value) end
function rules.present(self, attribute) return Arr.has(self.data, attribute) end
function rules.filled(self, attribute, value)
    return not Arr.has(self.data, attribute) or not isEmpty(value)
end
function rules.required_if(self, _, value, params)
    local other = tostring(Arr.get(self.data, params[1]))
    for i = 2, #params do
        if other == params[i] then return not isEmpty(value) end
    end
    return true
end
function rules.required_with(self, _, value, params)
    for _, other in ipairs(params) do
        if not isEmpty(Arr.get(self.data, other)) then return not isEmpty(value) end
    end
    return true
end
function rules.required_without(self, _, value, params)
    for _, other in ipairs(params) do
        if isEmpty(Arr.get(self.data, other)) then return not isEmpty(value) end
    end
    return true
end
function rules.string(_, _, value) return type(value) == "string" end
function rules.numeric(_, _, value) return isNumeric(value) end
function rules.integer(_, _, value) return isInteger(value) end
function rules.boolean(_, _, value)
    return value == true or value == false or value == 0 or value == 1 or value == "0" or value == "1"
end
function rules.array(_, _, value) return type(value) == "table" end
function rules.list(_, _, value) return type(value) == "table" and Arr.isList(value) end
function rules.accepted(_, _, value)
    return value == true or value == 1 or value == "1" or value == "yes" or value == "on" or value == "true"
end
function rules.declined(_, _, value)
    return value == false or value == 0 or value == "0" or value == "no" or value == "off" or value == "false"
end
function rules.email(_, _, value)
    return type(value) == "string" and value:match("^[%w%._%%+%-]+@[%w%.%-]+%.%a%a+$") ~= nil
end
function rules.url(_, _, value)
    return type(value) == "string" and value:match("^https?://[%w%-%.]+[%w]+[:%d]*[/%?#]?%S*$") ~= nil
end
function rules.uuid(_, _, value)
    return type(value) == "string" and #value == 36
        and value:match("^%x+%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x+$") ~= nil
end
function rules.alpha(_, _, value) return type(value) == "string" and value:match("^%a+$") ~= nil end
function rules.alpha_num(_, _, value) return type(value) == "string" and value:match("^%w+$") ~= nil end
function rules.alpha_dash(_, _, value) return type(value) == "string" and value:match("^[%w_%-]+$") ~= nil end
function rules.lowercase(_, _, value) return type(value) == "string" and value == value:lower() end
function rules.uppercase(_, _, value) return type(value) == "string" and value == value:upper() end
function rules.regex(_, _, value, params)
    return (type(value) == "string" or type(value) == "number")
        and tostring(value):match(table.concat(params, ",")) ~= nil
end
function rules.not_regex(self, attribute, value, params)
    return not rules.regex(self, attribute, value, params)
end
function rules.date(_, _, value)
    if type(value) ~= "string" then return false end
    local y, m, d = value:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)")
    if not y then return false end
    m, d = tonumber(m), tonumber(d)
    return m >= 1 and m <= 12 and d >= 1 and d <= 31
end
function rules.json(_, _, value)
    if type(value) ~= "string" then return false end
    return (pcall(require("Illuminate.Support.Json").decode, value))
end
function rules.digits(_, _, value, params)
    local s = tostring(value)
    return s:match("^%d+$") ~= nil and #s == tonumber(params[1])
end
function rules.min(self, attribute, value, params)
    return sizeOf(self, attribute, value) >= tonumber(params[1])
end
function rules.max(self, attribute, value, params)
    return sizeOf(self, attribute, value) <= tonumber(params[1])
end
function rules.between(self, attribute, value, params)
    local size = sizeOf(self, attribute, value)
    return size >= tonumber(params[1]) and size <= tonumber(params[2])
end
function rules.size(self, attribute, value, params)
    return sizeOf(self, attribute, value) == tonumber(params[1])
end
rules["in"] = function(_, _, value, params) return Arr.contains(params, tostring(value)) end
function rules.not_in(_, _, value, params) return not Arr.contains(params, tostring(value)) end
function rules.confirmed(self, attribute, value)
    return value == Arr.get(self.data, attribute .. "_confirmation")
end
function rules.same(self, _, value, params) return value == Arr.get(self.data, params[1]) end
function rules.different(self, _, value, params) return value ~= Arr.get(self.data, params[1]) end
function rules.starts_with(_, _, value, params)
    return type(value) == "string" and Str.startsWith(value, params)
end
function rules.ends_with(_, _, value, params)
    return type(value) == "string" and Str.endsWith(value, params)
end
function rules.unique(_, attribute, value, params)
    return dbCount(params[1], params[2] or attribute, value, params[3], params[4]) == 0
end
function rules.exists(_, attribute, value, params)
    return dbCount(params[1], params[2] or attribute, value) > 0
end

-- Rules that run even when the value is empty.
local implicit = {
    required = true, present = true, filled = true, accepted = true, declined = true,
    required_if = true, required_with = true, required_without = true,
}

local messages = {
    required = "The :attribute field is required.",
    present = "The :attribute field must be present.",
    filled = "The :attribute field must have a value.",
    required_if = "The :attribute field is required when :other is :value.",
    required_with = "The :attribute field is required when :values is present.",
    required_without = "The :attribute field is required when :values is not present.",
    string = "The :attribute field must be a string.",
    numeric = "The :attribute field must be a number.",
    integer = "The :attribute field must be an integer.",
    boolean = "The :attribute field must be true or false.",
    array = "The :attribute field must be an array.",
    list = "The :attribute field must be a list.",
    accepted = "The :attribute field must be accepted.",
    declined = "The :attribute field must be declined.",
    email = "The :attribute field must be a valid email address.",
    url = "The :attribute field must be a valid URL.",
    uuid = "The :attribute field must be a valid UUID.",
    alpha = "The :attribute field must only contain letters.",
    alpha_num = "The :attribute field must only contain letters and numbers.",
    alpha_dash = "The :attribute field must only contain letters, numbers, dashes, and underscores.",
    lowercase = "The :attribute field must be lowercase.",
    uppercase = "The :attribute field must be uppercase.",
    regex = "The :attribute field format is invalid.",
    not_regex = "The :attribute field format is invalid.",
    date = "The :attribute field must be a valid date.",
    json = "The :attribute field must be a valid JSON string.",
    digits = "The :attribute field must be :digits digits.",
    ["in"] = "The selected :attribute is invalid.",
    not_in = "The selected :attribute is invalid.",
    confirmed = "The :attribute field confirmation does not match.",
    same = "The :attribute field must match :other.",
    different = "The :attribute field and :other must be different.",
    starts_with = "The :attribute field must start with one of the following: :values.",
    ends_with = "The :attribute field must end with one of the following: :values.",
    unique = "The :attribute has already been taken.",
    exists = "The selected :attribute is invalid.",
    min = {
        numeric = "The :attribute field must be at least :min.",
        string = "The :attribute field must be at least :min characters.",
        array = "The :attribute field must have at least :min items.",
    },
    max = {
        numeric = "The :attribute field must not be greater than :max.",
        string = "The :attribute field must not be greater than :max characters.",
        array = "The :attribute field must not have more than :max items.",
    },
    between = {
        numeric = "The :attribute field must be between :min and :max.",
        string = "The :attribute field must be between :min and :max characters.",
        array = "The :attribute field must have between :min and :max items.",
    },
    size = {
        numeric = "The :attribute field must be :size.",
        string = "The :attribute field must be :size characters.",
        array = "The :attribute field must contain :size items.",
    },
}

local function parseRule(rule)
    if type(rule) ~= "string" then return rule, {} end
    local name, raw = rule:match("^([^:]+):(.*)$")
    if not name then return rule, {} end
    if name == "regex" or name == "not_regex" then return name, { raw } end
    return name, Str.split(raw, ",")
end

function Validator:__construct(data, ruleset, customMessages, customAttributes)
    self.data = data or {}
    self.customMessages = customMessages or {}
    self.customAttributes = customAttributes or {}
    self.rules = {}
    self.attributeOrder = {}
    self.afterCallbacks = {}

    for attribute, definition in pairs(ruleset or {}) do
        if type(definition) == "string" then definition = Str.split(definition, "|") end
        if type(definition) == "function" then definition = { definition } end
        self.rules[attribute] = definition
        self.attributeOrder[#self.attributeOrder + 1] = attribute
    end
    table.sort(self.attributeOrder)
end

function Validator.make(data, ruleset, customMessages, customAttributes)
    return Validator.new(data, ruleset, customMessages, customAttributes)
end

--- Register a custom rule: Validator.extend("shouty", function(attribute, value, params, validator) ... end, "message")
function Validator.extend(name, callback, message)
    Validator.extensions[name] = { callback = callback, message = message }
end

function Validator:hasRule(attribute, names)
    for _, rule in ipairs(self.rules[attribute] or {}) do
        local name = parseRule(rule)
        if Arr.contains(names, name) then return true end
    end
    return false
end

function Validator:after(callback)
    self.afterCallbacks[#self.afterCallbacks + 1] = callback
    return self
end

function Validator:formatMessage(attribute, rule, params, value)
    local message = self.customMessages[attribute .. "." .. rule] or self.customMessages[rule]
    if not message then
        local extension = Validator.extensions[rule]
        message = (extension and extension.message) or messages[rule]
            or "The :attribute field is invalid."
        if type(message) == "table" then
            local _, kind = sizeOf(self, attribute, value)
            message = message[kind]
        end
    end
    local label = self.customAttributes[attribute] or attribute:gsub("_", " ")
    local replacements = {
        attribute = label,
        min = params[1], size = params[1], digits = params[1],
        max = (rule == "between") and params[2] or params[1],
        other = params[1] and params[1]:gsub("_", " "),
        value = params[2],
        values = table.concat(params, ", "),
    }
    return (message:gsub(":(%a+)", function(key)
        local replacement = replacements[key]
        if replacement == nil then return nil end
        return tostring(replacement)
    end))
end

function Validator:passes()
    self.messages = MessageBag.new()
    self.validatedData = {}

    for _, attribute in ipairs(self.attributeOrder) do
        local definition = self.rules[attribute]
        local value = Arr.get(self.data, attribute)
        local present = Arr.has(self.data, attribute)
        local nullable = self:hasRule(attribute, { "nullable" })
        local bail = self:hasRule(attribute, { "bail" })
        local skip = self:hasRule(attribute, { "sometimes" }) and not present

        if not skip then
            for _, rule in ipairs(definition) do
                if type(rule) == "function" then
                    if not isEmpty(value) then
                        rule(attribute, value, function(message)
                            self.messages:add(attribute, (message:gsub(":attribute", attribute)))
                        end)
                    end
                else
                    local name, params = parseRule(rule)
                    if name ~= "nullable" and name ~= "sometimes" and name ~= "bail" then
                        local check = rules[name]
                        local extension = Validator.extensions[name]
                        if not check and not extension then
                            error(("Validation rule [%s] does not exist."):format(name), 0)
                        end
                        local shouldRun = implicit[name] or not isEmpty(value)
                        if value == nil and nullable and not implicit[name] then shouldRun = false end
                        if shouldRun then
                            local ok
                            if check then
                                ok = check(self, attribute, value, params)
                            else
                                ok = extension.callback(attribute, value, params, self)
                            end
                            if not ok then
                                self.messages:add(attribute, self:formatMessage(attribute, name, params, value))
                                if bail or name == "required" then break end
                            end
                        end
                    end
                end
            end
            if present then Arr.set(self.validatedData, attribute, value) end
        end
    end

    for _, callback in ipairs(self.afterCallbacks) do callback(self) end

    return self.messages:isEmpty()
end

function Validator:fails() return not self:passes() end

function Validator:errors()
    if not self.messages then self:passes() end
    return self.messages
end

function Validator:validated()
    if not self.messages then self:passes() end
    if self.messages:isNotEmpty() then error(ValidationException.new(self), 0) end
    return self.validatedData
end

function Validator:validate()
    if self:fails() then error(ValidationException.new(self), 0) end
    return self.validatedData
end

return Validator
