--- Illuminate\Routing\UrlGenerator

local class = require("Illuminate.Support.class")

local UrlGenerator = class("UrlGenerator")

function UrlGenerator:__construct(router, root)
    self.router = router
    self.root = (root or "http://localhost"):gsub("/+$", "")
end

function UrlGenerator:to(path)
    if path:match("^%a[%w+.-]*://") then return path end
    return self.root .. "/" .. path:gsub("^/+", "")
end

function UrlGenerator:route(name, parameters, absolute)
    local route = self.router:getByName(name)
    if not route then error(("Route [%s] not defined."):format(name), 0) end
    local path = route:url(parameters)
    if absolute == false then return path end
    return self.root .. (path == "/" and "" or path)
end

function UrlGenerator:asset(path) return self:to(path) end

return UrlGenerator
