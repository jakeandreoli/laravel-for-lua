return {

    -- Supported: "array", "file"
    default = env("CACHE_STORE", "file"),

    path = storage_path("framework/cache"),

}
