--- Symfony\Component\HttpKernel\Exception\HttpException, roughly.

local class = require("Illuminate.Support.class")

local HttpException = class("HttpException")

HttpException.statusTexts = {
    [200] = "OK", [201] = "Created", [202] = "Accepted", [204] = "No Content",
    [301] = "Moved Permanently", [302] = "Found", [303] = "See Other", [304] = "Not Modified",
    [307] = "Temporary Redirect", [308] = "Permanent Redirect",
    [400] = "Bad Request", [401] = "Unauthorized", [402] = "Payment Required",
    [403] = "Forbidden", [404] = "Not Found", [405] = "Method Not Allowed",
    [409] = "Conflict", [410] = "Gone", [418] = "I'm a teapot", [419] = "Page Expired",
    [422] = "Unprocessable Content", [429] = "Too Many Requests",
    [500] = "Internal Server Error", [502] = "Bad Gateway", [503] = "Service Unavailable",
}

function HttpException:__construct(status, message, headers)
    self.status = status or 500
    self.message = (message and message ~= "") and message
        or HttpException.statusTexts[self.status] or "Error"
    self.headers = headers or {}
end

function HttpException:getStatusCode() return self.status end
function HttpException:getMessage() return self.message end

function HttpException:__tostring()
    return ("HttpException [%d]: %s"):format(self.status, self.message)
end

return HttpException
