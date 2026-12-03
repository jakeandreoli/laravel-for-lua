local Model = require("Illuminate.Database.Eloquent.Model")

local Post = Model.extend("Post", {
    fillable = { "user_id", "title", "body", "published" },

    casts = { published = "boolean" },

    relations = {
        user = function(post) return post:belongsTo((require("App.Models.User"))) end,
    },
})

--- Post.query():published():get()
function Post.scopePublished(query)
    return query:where("published", 1)
end

return Post
