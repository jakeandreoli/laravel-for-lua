return {

    default = env("DB_CONNECTION", "sqlite"),

    connections = {

        sqlite = {
            driver = "sqlite",
            database = env("DB_DATABASE", database_path("database.sqlite")),
            foreign_key_constraints = true,
        },

        -- Used automatically by `lua artisan test`.
        testing = {
            driver = "sqlite",
            database = ":memory:",
        },

        mysql = {
            driver = "mysql",
            host = env("DB_HOST", "127.0.0.1"),
            port = env("DB_PORT", "3306"),
            database = env("DB_DATABASE", "laravel"),
            username = env("DB_USERNAME", "root"),
            password = env("DB_PASSWORD", ""),
        },

        pgsql = {
            driver = "pgsql",
            host = env("DB_HOST", "127.0.0.1"),
            port = env("DB_PORT", "5432"),
            database = env("DB_DATABASE", "laravel"),
            username = env("DB_USERNAME", "root"),
            password = env("DB_PASSWORD", ""),
        },

    },

    migrations = "migrations",

}
