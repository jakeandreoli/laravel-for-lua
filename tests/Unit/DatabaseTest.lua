local Facades = require("Illuminate.Support.Facades")
local DB, Schema = Facades.DB, Facades.Schema
local Model = require("Illuminate.Database.Eloquent.Model")

local function sql(query)
    return (query:toSql())
end

describe("Query builder SQL", function()
    it("compiles selects with wheres", function()
        local query = DB.table("users"):select("id", "name as n"):where("age", ">", 18)
            :where("active", true):orWhere("role", "admin")
        expect(sql(query)):toBe('select "id", "name" as "n" from "users" where "age" > ? and "active" = ? or "role" = ?')
        expect(query:getBindings()):toEqual({ 18, true, "admin" })
    end)

    it("compiles nested, in, null and between clauses", function()
        local query = DB.table("users")
            :where(function(q) q:where("a", 1):orWhere("b", 2) end)
            :whereIn("id", { 1, 2, 3 }):whereNull("deleted_at"):whereNotNull("email")
            :whereBetween("age", { 18, 30 }):whereNotIn("role", { "bot" })
        expect(sql(query)):toBe('select * from "users" where ("a" = ? or "b" = ?) and "id" in (?, ?, ?) '
            .. 'and "deleted_at" is null and "email" is not null and "age" between ? and ? and "role" not in (?)')
        expect(query:getBindings()):toEqual({ 1, 2, 1, 2, 3, 18, 30, "bot" })
    end)

    it("handles empty whereIn without invalid SQL", function()
        expect(sql(DB.table("users"):whereIn("id", {}))):toBe('select * from "users" where 0 = 1')
    end)

    it("compiles joins, grouping, ordering and limits", function()
        local query = DB.table("posts")
            :join("users", "users.id", "=", "posts.user_id")
            :leftJoin("comments", "comments.post_id", "posts.id")
            :groupBy("users.id"):having("total", ">", 1)
            :orderBy("posts.id", "desc"):limit(10):offset(20)
        expect(sql(query)):toBe('select * from "posts" inner join "users" on "users"."id" = "posts"."user_id" '
            .. 'left join "comments" on "comments"."post_id" = "posts"."id" group by "users"."id" '
            .. 'having "total" > ? order by "posts"."id" desc limit 10 offset 20')
    end)

    it("rejects illegal operators and directions", function()
        expect(function() DB.table("users"):where("id", "; drop table users", 1) end):toThrow("Illegal operator")
        expect(function() DB.table("users"):orderBy("id", "sideways") end):toThrow("Order direction")
    end)
end)

describe("Database", function()
    beforeEach(function() refreshDatabase() end)

    it("inserts, selects, updates and deletes", function()
        local id = DB.table("users"):insertGetId({ name = "Taylor", email = "taylor@laravel.com" })
        DB.table("users"):insert({
            { name = "Jess", email = "jess@laravel.com" },
            { name = "Nuno", email = "nuno@laravel.com" },
        })

        expect(id):toBe(1)
        expect(DB.table("users"):count()):toBe(3)
        expect(DB.table("users"):where("name", "like", "J%"):value("email")):toBe("jess@laravel.com")
        expect(DB.table("users"):orderByDesc("id"):pluck("name"):all()):toEqual({ "Nuno", "Jess", "Taylor" })
        expect(DB.table("users"):where("id", id):update({ name = "Otwell" })):toBe(1)
        expect(DB.table("users"):find(id).name):toBe("Otwell")
        expect(DB.table("users"):where("id", ">", 1):delete()):toBe(2)
        expect(DB.table("users"):exists()):toBeTrue()
    end)

    it("escapes hostile values instead of executing them", function()
        local evil = "Robert'); DROP TABLE users;-- ?"
        DB.table("users"):insert({ name = evil, email = "bobby@tables.com" })
        expect(DB.table("users"):where("name", evil):count()):toBe(1)
        expect(DB.table("users"):first().name):toBe(evil)
        expect(Schema.hasTable("users")):toBeTrue()
    end)

    it("stores and reads back NULL", function()
        DB.table("users"):insert({ name = "Ghost", email = "ghost@example.com" })
        expect(DB.table("users"):whereNull("password"):count()):toBe(1)
        DB.table("users"):update({ password = "x" })
        DB.table("users"):update({ password = DB.raw("NULL") })
        expect(DB.table("users"):first().password):toBeNil()
    end)

    it("aggregates and paginates", function()
        for i = 1, 25 do
            DB.table("users"):insert({ name = "User " .. i, email = i .. "@example.com" })
        end
        expect(DB.table("users"):max("id")):toBe(25)
        expect(DB.table("users"):sum("id")):toBe(325)

        local page = DB.table("users"):orderBy("id"):paginate(10, 3)
        expect(page.total):toBe(25)
        expect(page.last_page):toBe(3)
        expect(page.data:count()):toBe(5)
        expect(page.data:first().name):toBe("User 21")
        expect(page.from):toBe(21)
        expect(page.to):toBe(25)
    end)

    it("increments and upserts", function()
        DB.table("users"):insert({ name = "A", email = "a@example.com" })
        DB.table("posts"):insert({ user_id = 1, title = "t", published = 0 })
        DB.table("posts"):where("id", 1):increment("published", 1)
        expect(DB.table("posts"):find(1).published):toBe(1)

        DB.table("users"):updateOrInsert({ email = "a@example.com" }, { name = "Updated" })
        DB.table("users"):updateOrInsert({ email = "b@example.com" }, { name = "Created" })
        expect(DB.table("users"):count()):toBe(2)
        expect(DB.table("users"):find(1).name):toBe("Updated")
    end)

    it("rolls back failed transactions and commits successful ones", function()
        local ok = pcall(function()
            DB.transaction(function()
                DB.table("users"):insert({ name = "Temp", email = "temp@example.com" })
                error("abort")
            end)
        end)
        expect(ok):toBeFalse()
        expect(DB.table("users"):count()):toBe(0)
        expect(DB.transactionLevel()):toBe(0)

        DB.transaction(function()
            DB.table("users"):insert({ name = "Kept", email = "kept@example.com" })
            pcall(function()
                DB.transaction(function()
                    DB.table("users"):insert({ name = "Nested", email = "nested@example.com" })
                    error("inner abort")
                end)
            end)
        end)
        expect(DB.table("users"):pluck("name"):all()):toEqual({ "Kept" })
    end)

    it("enforces unique and foreign key constraints", function()
        DB.table("users"):insert({ name = "A", email = "dup@example.com" })
        expect(function() DB.table("users"):insert({ name = "B", email = "dup@example.com" }) end):toThrow("UNIQUE")
        expect(function() DB.table("posts"):insert({ user_id = 999, title = "orphan" }) end):toThrow("FOREIGN KEY")
    end)

    it("logs queries", function()
        DB.flushQueryLog()
        DB.enableQueryLog()
        DB.table("users"):where("id", 1):get()
        DB.disableQueryLog()
        local log = DB.getQueryLog()
        expect(log[#log].query):toBe('select * from "users" where "id" = ?')
        expect(log[#log].bindings):toEqual({ 1 })
    end)
end)

describe("Schema", function()
    beforeEach(function() refreshDatabase() end)

    it("creates, alters and drops tables", function()
        Schema.create("flights", function(table)
            table:id()
            table:string("name", 100)
            table:string("airline"):default("Lua Air")
            table:decimal("price", 8, 2):nullable()
            table:enum("status", { "on-time", "delayed" }):default("on-time")
            table:json("meta"):nullable()
            table:timestamps()
            table:softDeletes()
            table:unique({ "name", "airline" })
        end)

        expect(Schema.hasTable("flights")):toBeTrue()
        expect(Schema.hasColumns("flights", { "id", "name", "price", "deleted_at" })):toBeTrue()

        DB.table("flights"):insert({ name = "LU1" })
        expect(DB.table("flights"):first().airline):toBe("Lua Air")
        expect(function() DB.table("flights"):insert({ name = "LU2", status = "vibes" }) end):toThrow("CHECK")
        expect(function() DB.table("flights"):insert({ name = "LU1" }) end):toThrow("UNIQUE")

        Schema.table("flights", function(table)
            table:integer("seats"):default(0)
            table:renameColumn("airline", "carrier")
        end)
        expect(Schema.hasColumn("flights", "seats")):toBeTrue()
        expect(Schema.hasColumn("flights", "carrier")):toBeTrue()
        expect(Schema.hasColumn("flights", "airline")):toBeFalse()

        Schema.rename("flights", "trips")
        expect(Schema.hasTable("trips")):toBeTrue()
        Schema.dropIfExists("trips")
        Schema.dropIfExists("trips")
        expect(Schema.hasTable("trips")):toBeFalse()
    end)
end)

describe("Migrator", function()
    it("runs, reports, rolls back and resets", function()
        local migrator = app:make("migrator")
        migrator.output = nil
        migrator:fresh()

        expect(Schema.hasTable("users")):toBeTrue()
        expect(#migrator:run()):toBe(0)
        local status = migrator:status()
        expect(status[1].ran):toBeTrue()
        expect(status[1].batch):toBe(1)

        expect(migrator:rollback(1)):toEqual({ "0001_01_01_000001_create_posts_table" })
        expect(Schema.hasTable("posts")):toBeFalse()
        expect(Schema.hasTable("users")):toBeTrue()

        expect(migrator:run()):toEqual({ "0001_01_01_000001_create_posts_table" })
        expect(migrator:status()[2].batch):toBe(2)

        migrator:reset()
        expect(Schema.hasTable("users")):toBeFalse()
        expect(Schema.hasTable("migrations")):toBeTrue()
    end)
end)

describe("Eloquent", function()
    local User = require("App.Models.User")
    local Post = require("App.Models.Post")

    beforeEach(function() refreshDatabase() end)

    it("creates models with timestamps and keys", function()
        local user = User.create({ name = "Taylor", email = "taylor@laravel.com" })
        expect(user.id):toBe(1)
        expect(user.exists):toBeTrue()
        expect(user.wasRecentlyCreated):toBeTrue()
        expect(user.created_at):toMatch("^%d%d%d%d%-%d%d%-%d%d %d%d:%d%d:%d%d$")
        expect(User.count()):toBe(1)
    end)

    it("guards against mass assignment", function()
        local user = User.create({ name = "A", email = "a@example.com", id = 99, remember_token = "x" })
        expect(user.id):toBe(1)
        expect(user.remember_token):toBeNil()

        local Guarded = Model.extend("Guarded", { table = "users" })
        expect(function() Guarded.create({ name = "x" }) end):toThrow("Add [name] to fillable property")
    end)

    it("tracks dirty attributes and only updates changes", function()
        local user = User.create({ name = "Taylor", email = "taylor@laravel.com" })
        expect(user:isDirty()):toBeFalse()
        user.name = "Otwell"
        expect(user:isDirty("name")):toBeTrue()
        expect(user:isDirty("email")):toBeFalse()

        DB.flushQueryLog()
        DB.enableQueryLog()
        user:save()
        DB.disableQueryLog()
        local log = DB.getQueryLog()
        expect(#log):toBe(1)
        expect(log[1].query):toMatch('^update "users" set "name" = %?')
        expect(log[1].query).not_:toContain('"email"')
        expect(User.find(1).name):toBe("Otwell")
        expect(user:isDirty()):toBeFalse()
    end)

    it("sets attributes to NULL", function()
        local user = User.create({ name = "A", email = "a@example.com", password = "secret" })
        user.password = nil
        user:save()
        expect(DB.table("users"):whereNull("password"):count()):toBe(1)
    end)

    it("finds, fails and deletes", function()
        local user = User.create({ name = "A", email = "a@example.com" })
        expect(User.find(1):is(user)):toBeTrue()
        expect(User.find(2)):toBeNil()
        expect(function() User.findOrFail(2) end):toThrow("No query results for model [User]")
        expect(User.where("email", "a@example.com"):first().name):toBe("A")
        user:delete()
        expect(user.exists):toBeFalse()
        expect(User.count()):toBe(0)
    end)

    it("supports firstOrCreate and updateOrCreate", function()
        User.firstOrCreate({ email = "a@example.com" }, { name = "First" })
        User.firstOrCreate({ email = "a@example.com" }, { name = "Second" })
        expect(User.count()):toBe(1)
        expect(User.first().name):toBe("First")
        User.updateOrCreate({ email = "a@example.com" }, { name = "Third" })
        expect(User.count()):toBe(1)
        expect(User.first().name):toBe("Third")
    end)

    it("casts attributes and hides hidden ones", function()
        local user = User.create({ name = "A", email = "a@example.com", password = "secret" })
        local post = Post.create({ user_id = user.id, title = "T", published = true })
        expect(Post.find(post.id).published):toBeTrue()
        expect(DB.table("posts"):first().published):toBe(1)
        expect(user:toArray().password):toBeNil()
        expect(user:toArray().email):toBe("a@example.com")
        expect(user:toJson()).not_:toContain("secret")
    end)

    it("applies local scopes", function()
        local user = User.create({ name = "A", email = "a@example.com" })
        Post.create({ user_id = user.id, title = "Live", published = true })
        Post.create({ user_id = user.id, title = "Draft" })
        expect(Post.query():published():pluck("title"):all()):toEqual({ "Live" })
        expect(Post.where("user_id", user.id):published():count()):toBe(1)
    end)

    it("lazy loads relationships once", function()
        local user = User.create({ name = "A", email = "a@example.com" })
        user:relation("posts"):create({ title = "One" })
        user:relation("posts"):create({ title = "Two" })

        expect(user.posts:count()):toBe(2)
        expect(Post.first().user.name):toBe("A")
        expect(user:relation("posts"):where("title", "Two"):count()):toBe(1)

        DB.flushQueryLog()
        DB.enableQueryLog()
        local _ = user.posts, user.posts
        DB.disableQueryLog()
        expect(#DB.getQueryLog()):toBe(0)
    end)

    it("eager loads without N+1 queries", function()
        for i = 1, 3 do
            local user = User.create({ name = "U" .. i, email = i .. "@example.com" })
            user:relation("posts"):createMany({ { title = "a" }, { title = "b" } })
        end
        User.create({ name = "Lonely", email = "lonely@example.com" })

        DB.flushQueryLog()
        DB.enableQueryLog()
        local users = User.with("posts.user"):orderBy("id"):get()
        local titles = 0
        users:each(function(user)
            user.posts:each(function(post) titles = titles + (post.user.id == user.id and 1 or 0) end)
        end)
        DB.disableQueryLog()

        expect(titles):toBe(6)
        expect(users:last().posts:count()):toBe(0)
        expect(#DB.getQueryLog()):toBe(3)
    end)

    it("serializes loaded relations", function()
        local user = User.create({ name = "A", email = "a@example.com" })
        user:relation("posts"):create({ title = "One" })
        local data = User.with("posts"):first():toArray()
        expect(data.posts[1].title):toBe("One")
    end)

    it("fires model events and lets them cancel", function()
        local Audited = Model.extend("Audited", { table = "users", fillable = { "name", "email" } })
        local log = {}
        Audited.creating(function(model)
            log[#log + 1] = "creating"
            if model.name == "blocked" then return false end
        end)
        Audited.created(function() log[#log + 1] = "created" end)
        Audited.deleted(function() log[#log + 1] = "deleted" end)

        local model = Audited.create({ name = "ok", email = "ok@example.com" })
        Audited.create({ name = "blocked", email = "blocked@example.com" })
        model:delete()

        expect(log):toEqual({ "creating", "created", "creating", "deleted" })
        expect(Audited.count()):toBe(0)
    end)

    it("soft deletes and restores", function()
        Schema.table("users", function(table) table:softDeletes() end)
        local Member = Model.extend("Member", { table = "users", fillable = { "name", "email" }, softDeletes = true })

        local member = Member.create({ name = "A", email = "a@example.com" })
        Member.create({ name = "B", email = "b@example.com" })
        member:delete()

        expect(member:trashed()):toBeTrue()
        expect(Member.count()):toBe(1)
        expect(Member.find(member.id)):toBeNil()
        expect(Member.withTrashed():count()):toBe(2)
        expect(Member.onlyTrashed():first().name):toBe("A")

        member:restore()
        expect(Member.count()):toBe(2)
        member:forceDelete()
        expect(Member.withTrashed():count()):toBe(1)
    end)

    it("supports accessors and mutators", function()
        local Shouty = Model.extend("Shouty", { table = "users", fillable = { "name", "email" } })
        function Shouty:getNameAttribute(value) return value and value:upper() end
        function Shouty:setEmailAttribute(value) self._attributes.email = value:lower() end

        local model = Shouty.create({ name = "taylor", email = "TAYLOR@LARAVEL.COM" })
        expect(model.name):toBe("TAYLOR")
        expect(DB.table("users"):first().name):toBe("taylor")
        expect(model.email):toBe("taylor@laravel.com")
    end)

    it("handles many-to-many relationships", function()
        Schema.create("roles", function(table) table:id(); table:string("name") end)
        Schema.create("member_role", function(table)
            table:foreignId("member_id"); table:foreignId("role_id"); table:string("level"):nullable()
        end)
        local Role = Model.extend("Role", { fillable = { "name" }, timestamps = false })
        local Member
        Member = Model.extend("Member", {
            table = "users", fillable = { "name", "email" },
            relations = { roles = function(member) return member:belongsToMany(Role):withPivot("level") end },
        })

        local member = Member.create({ name = "A", email = "a@example.com" })
        local other = Member.create({ name = "B", email = "b@example.com" })
        local admin, editor, viewer = Role.create({ name = "admin" }), Role.create({ name = "editor" }), Role.create({ name = "viewer" })

        member:relation("roles"):attach(admin.id, { level = "high" })
        member:relation("roles"):attach({ editor.id })
        other:relation("roles"):attach(viewer)

        expect(member.roles:pluck("name"):all()):toEqual({ "admin", "editor" })
        expect(member.roles:first():getRelation("pivot").level):toBe("high")
        expect(member.roles:first().id):toBe(admin.id)

        local changes = member:relation("roles"):sync({ editor.id, viewer.id })
        expect(changes.attached):toEqual({ viewer.id })
        expect(changes.detached):toEqual({ admin.id })

        local loaded = Member.with("roles"):orderBy("id"):get()
        expect(loaded:first().roles:pluck("name"):all()):toEqual({ "editor", "viewer" })
        expect(loaded:last().roles:pluck("name"):all()):toEqual({ "viewer" })

        member:relation("roles"):detach()
        expect(member:relation("roles"):count()):toBe(0)
    end)
end)
