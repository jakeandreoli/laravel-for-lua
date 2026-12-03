local Validator = require("Illuminate.Validation.Validator")

local function errorsFor(data, rules)
    return Validator.make(data, rules):errors()
end

describe("Validator", function()
    it("passes valid data and returns only validated keys", function()
        local validated = Validator.make(
            { name = "Taylor", email = "taylor@laravel.com", extra = "ignored" },
            { name = "required|string|max:255", email = "required|email" }
        ):validate()
        expect(validated):toEqual({ name = "Taylor", email = "taylor@laravel.com" })
    end)

    it("reports required fields", function()
        local errors = errorsFor({ name = "" }, { name = "required", email = "required" })
        expect(errors:first("name")):toBe("The name field is required.")
        expect(errors:has("email")):toBeTrue()
    end)

    it("skips other rules for empty optional fields", function()
        expect(Validator.make({}, { nickname = "string|min:3" }):passes()):toBeTrue()
        expect(Validator.make({ nickname = "ab" }, { nickname = "nullable|string|min:3" }):passes()):toBeFalse()
    end)

    it("applies sometimes only when present", function()
        expect(Validator.make({}, { age = "sometimes|required|integer" }):passes()):toBeTrue()
        expect(Validator.make({ age = "" }, { age = "sometimes|required|integer" }):passes()):toBeFalse()
    end)

    it("measures size by type", function()
        expect(errorsFor({ name = "ab" }, { name = "string|min:3" }):first())
            :toBe("The name field must be at least 3 characters.")
        expect(errorsFor({ age = 17 }, { age = "integer|min:18" }):first())
            :toBe("The age field must be at least 18.")
        expect(errorsFor({ age = "17" }, { age = "numeric|min:18" }):first())
            :toBe("The age field must be at least 18.")
        expect(errorsFor({ tags = { "a" } }, { tags = "array|min:2" }):first())
            :toBe("The tags field must have at least 2 items.")
        expect(Validator.make({ code = "abcd" }, { code = "size:4" }):passes()):toBeTrue()
        expect(Validator.make({ n = 5 }, { n = "between:1,10" }):passes()):toBeTrue()
    end)

    it("validates formats", function()
        expect(Validator.make({ v = "not-an-email" }, { v = "email" }):fails()):toBeTrue()
        expect(Validator.make({ v = "https://laravel.com/docs" }, { v = "url" }):passes()):toBeTrue()
        expect(Validator.make({ v = "2026-03-17" }, { v = "date" }):passes()):toBeTrue()
        expect(Validator.make({ v = "2026-13-40" }, { v = "date" }):fails()):toBeTrue()
        expect(Validator.make({ v = "abc-123" }, { v = "alpha_dash" }):passes()):toBeTrue()
        expect(Validator.make({ v = "abc 123" }, { v = "alpha_num" }):fails()):toBeTrue()
        expect(Validator.make({ v = '{"a":1}' }, { v = "json" }):passes()):toBeTrue()
        expect(Validator.make({ v = "AB12" }, { v = "regex:^%u%u%d%d$" }):passes()):toBeTrue()
    end)

    it("validates membership and comparisons", function()
        expect(Validator.make({ role = "admin" }, { role = "in:admin,editor" }):passes()):toBeTrue()
        expect(Validator.make({ role = "hacker" }, { role = "in:admin,editor" }):fails()):toBeTrue()
        expect(Validator.make({ role = "admin" }, { role = "not_in:admin" }):fails()):toBeTrue()
        expect(Validator.make({ password = "secret", password_confirmation = "secret" },
            { password = "confirmed" }):passes()):toBeTrue()
        expect(Validator.make({ password = "secret", password_confirmation = "nope" },
            { password = "confirmed" }):fails()):toBeTrue()
        expect(Validator.make({ a = 1, b = 1 }, { a = "different:b" }):fails()):toBeTrue()
    end)

    it("supports conditional requirements", function()
        local rules = { reason = "required_if:status,rejected" }
        expect(Validator.make({ status = "rejected" }, rules):fails()):toBeTrue()
        expect(Validator.make({ status = "approved" }, rules):passes()):toBeTrue()
    end)

    it("validates nested attributes", function()
        local validator = Validator.make({ user = { email = "bad" } }, { ["user.email"] = "required|email" })
        expect(validator:fails()):toBeTrue()
        expect(validator:errors():has("user.email")):toBeTrue()
    end)

    it("accepts closures and custom rules", function()
        local validator = Validator.make({ name = "php" }, {
            name = { "required", function(attribute, value, fail)
                if value == "php" then fail("The :attribute must not be php.") end
            end },
        })
        expect(validator:errors():first("name")):toBe("The name must not be php.")

        Validator.extend("shouty", function(_, value) return value == value:upper() end, "The :attribute must be shouted.")
        expect(errorsFor({ title = "quiet" }, { title = "shouty" }):first()):toBe("The title must be shouted.")
    end)

    it("uses custom messages", function()
        local validator = Validator.make({}, { name = "required" }, { ["name.required"] = "We need a name." })
        expect(validator:errors():first("name")):toBe("We need a name.")
    end)

    it("throws a validation exception from validate()", function()
        local ok, exception = pcall(function()
            Validator.make({}, { name = "required", email = "required" }):validate()
        end)
        expect(ok):toBeFalse()
        expect(exception.status):toBe(422)
        expect(exception.message):toBe("The email field is required. (and 1 more error)")
        expect(exception:errors().name[1]):toBe("The name field is required.")
    end)

    it("rejects unknown rules", function()
        expect(function() Validator.make({ a = 1 }, { a = "vibes" }):passes() end):toThrow("does not exist")
    end)
end)
