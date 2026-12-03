local Controller = require("App.Http.Controllers.Controller")
local Post = require("App.Models.Post")

local PostController = Controller.extend("PostController")

local rules = {
    user_id = "required|integer|exists:users,id",
    title = "required|string|max:255",
    body = "nullable|string",
    published = "sometimes|boolean",
}

--- Display a listing of the resource.
function PostController:index(request)
    return Post.with("user")
        :when(request:boolean("published"), function(query) return query:published() end)
        :latest("id")
        :get()
end

--- Store a newly created resource in storage.
function PostController:store(request)
    local post = Post.create(request:validate(rules))

    return response():json(post, 201)
end

--- Display the specified resource.
function PostController:show(_, id)
    return Post.with("user"):findOrFail(id)
end

--- Update the specified resource in storage.
function PostController:update(request, id)
    local post = Post.findOrFail(id)

    post:update(request:validate({
        title = "sometimes|required|string|max:255",
        body = "nullable|string",
        published = "sometimes|boolean",
    }))

    return post
end

--- Remove the specified resource from storage.
function PostController:destroy(_, id)
    Post.findOrFail(id):delete()

    return response():noContent()
end

return PostController
