return {

    --[[
    |--------------------------------------------------------------------------
    | Application Name
    |--------------------------------------------------------------------------
    ]]

    name = env("APP_NAME", "Laravel"),

    env = env("APP_ENV", "production"),

    debug = env("APP_DEBUG", false),

    url = env("APP_URL", "http://localhost"),

    key = env("APP_KEY"),

    --[[
    |--------------------------------------------------------------------------
    | Autoloaded Service Providers
    |--------------------------------------------------------------------------
    ]]

    providers = {
        "App.Providers.AppServiceProvider",
    },

}
