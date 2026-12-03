local LogRequests = {}
LogRequests.__index = LogRequests

function LogRequests.new() return setmetatable({}, LogRequests) end

--- Handle an incoming request.
function LogRequests:handle(request, next)
    local response = next(request)

    info(("%s %s"):format(request:method(), request:getPathInfo()), { status = response:getStatusCode() })

    return response
end

return LogRequests
