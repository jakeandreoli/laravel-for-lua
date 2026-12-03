local Model = require("Illuminate.Database.Eloquent.Model")

local User = Model.extend("User", {
    fillable = { "name", "email", "password" },

    hidden = { "password", "remember_token" },

    relations = {
        posts = function(user) return user:hasMany((require("App.Models.Post"))) end,
    },
})

return User
