return {
    --- Run the migrations.
    up = function(schema)
        schema:create("users", function(table)
            table:id()
            table:string("name")
            table:string("email"):unique()
            table:string("password"):nullable()
            table:rememberToken()
            table:timestamps()
        end)
    end,

    --- Reverse the migrations.
    down = function(schema)
        schema:dropIfExists("users")
    end,
}
