--- Illuminate\Foundation\Exceptions\Handler

local class = require("Illuminate.Support.class")
local Str = require("Illuminate.Support.Str")
local Response = require("Illuminate.Http.Response")
local HttpException = require("Illuminate.Http.HttpException")
local ValidationException = require("Illuminate.Validation.ValidationException")

local Handler = class("ExceptionHandler")

function Handler:__construct(app)
    self.app = app
    self.renderCallbacks = {}
    self.reportCallbacks = {}
    self.dontReport = { HttpException, ValidationException }
end

--- exceptions:render(function(exception, request) return response end)
function Handler:render(callback)
    self.renderCallbacks[#self.renderCallbacks + 1] = callback
    return self
end

--- exceptions:report(function(exception) ... end)
function Handler:report(callback)
    self.reportCallbacks[#self.reportCallbacks + 1] = callback
    return self
end

local function isInstance(exception, klass)
    return type(exception) == "table" and type(exception.instanceOf) == "function"
        and exception:instanceOf(klass)
end

local function message(exception)
    if type(exception) == "table" then
        return exception.message or tostring(exception)
    end
    return tostring(exception)
end

function Handler:reportException(exception, trace)
    for _, klass in ipairs(self.dontReport) do
        if isInstance(exception, klass) then return end
    end
    for _, callback in ipairs(self.reportCallbacks) do
        if callback(exception) == false then return end
    end
    if self.app:bound("log") then
        self.app:make("log"):error(message(exception), trace and { trace = trace } or nil)
    end
end

local function errorPage(status, title, detail)
    return ([[<!DOCTYPE html>
<html lang="en">
<head><meta charset="utf-8"><title>%s</title>
<style>body{font-family:ui-sans-serif,system-ui,sans-serif;background:#0a0a0a;color:#a1a1aa;display:flex;
align-items:center;justify-content:center;min-height:100vh;margin:0}main{text-align:center;max-width:60rem;padding:2rem}
h1{font-size:1.1rem;font-weight:400;letter-spacing:.1em;text-transform:uppercase}
h1 b{color:#fff;border-right:1px solid #3f3f46;padding-right:1rem;margin-right:1rem}
pre{text-align:left;background:#18181b;padding:1rem;border-radius:.5rem;overflow:auto;color:#fca5a5;font-size:.8rem}</style>
</head><body><main><h1><b>%d</b>%s</h1>%s</main></body></html>]]):format(Str.e(title), status, Str.e(title), detail or "")
end

function Handler:toResponse(request, exception, trace)
    for _, callback in ipairs(self.renderCallbacks) do
        local response = callback(exception, request)
        if response ~= nil then return Response.from(response) end
    end

    local expectsJson = request and request:expectsJson()

    if isInstance(exception, ValidationException) then
        if expectsJson then
            return Response.json_({ message = exception.message, errors = exception:errors() }, 422)
        end
        local back = request and request:header("Referer") or "/"
        local response = Response.redirect(back, 302)
        response.exception = exception
        return response
    end

    local debug = self.app:bound("config") and self.app:make("config"):get("app.debug", false)

    if isInstance(exception, HttpException) then
        local status = exception.status
        local response
        if expectsJson then
            response = Response.json_({ message = exception.message }, status)
        else
            local view = self.app:bound("view") and self.app:make("view")
            if view and view:exists("errors." .. status) then
                response = Response.new(view:make("errors." .. status, { exception = exception }):render(), status)
            else
                local title = HttpException.statusTexts[status] or "Error"
                local detail = exception.message ~= title and ("<p>" .. Str.e(exception.message) .. "</p>") or ""
                response = Response.new(errorPage(status, title, detail), status)
            end
        end
        response:withHeaders(exception.headers or {})
        response.exception = exception
        return response
    end

    local text = message(exception)
    local response
    if expectsJson then
        local payload = { message = debug and text or "Server Error" }
        if debug and trace then payload.trace = Str.split(trace, "\n") end
        response = Response.json_(payload, 500)
    else
        local detail = debug and ("<pre>" .. Str.e(text) .. "\n\n" .. Str.e(trace or "") .. "</pre>") or ""
        response = Response.new(errorPage(500, "Server Error", detail), 500)
    end
    response.exception = exception
    return response
end

return Handler
