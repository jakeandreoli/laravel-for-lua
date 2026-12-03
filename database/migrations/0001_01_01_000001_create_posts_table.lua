return {
    --- Run the migrations.
    up = function(schema)
        schema:create("posts", function(table)
            table:id()
            table:foreignId("user_id"):constrained():cascadeOnDelete()
            table:string("title")
            table:text("body"):nullable()
            table:boolean("published"):default(false)
            table:timestamps()
        end)
    end,

    --- Reverse the migrations.
    down = function(schema)
        schema:dropIfExists("posts")
    end,
}
