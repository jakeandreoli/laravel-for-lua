rockspec_format = "3.0"
package = "laravel-for-lua"
version = "13.0.0-1"

source = {
    url = "git+https://github.com/jakeandreoli/laravel-for-lua.git",
    branch = "main",
}

description = {
    summary = "Laravel 13, ported to Lua. Unmaintained on arrival.",
    detailed = [[
        Routing, Eloquent, Blade, validation, migrations and Artisan,
        reimplemented in pure Lua 5.4. A joke that runs.
    ]],
    homepage = "https://github.com/jakeandreoli/laravel-for-lua",
    license = "MIT",
}

dependencies = {
    "lua >= 5.4",
    "luasql-sqlite3",
    "luasocket",
}

build = {
    type = "none",
    install = {
        lua = {},
    },
    copy_directories = { "src" },
}
