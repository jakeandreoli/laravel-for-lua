<div align="center">

<img src="art/logo.svg" alt="Laravel for Lua" width="620">

<h3>The PHP framework for web artisans. Minus the PHP. Minus the artisans.</h3>

<p>
<img src="https://img.shields.io/badge/laravel-13.x-ff2d20?style=flat-square" alt="Laravel: 13.x">
<img src="https://img.shields.io/badge/language-not%20PHP-000080?style=flat-square" alt="Language: not PHP">
<img src="https://img.shields.io/badge/maintained-no-critical?style=flat-square" alt="Maintained: no">
<img src="https://img.shields.io/badge/code%20read%20by%20owner-0%20lines-lightgrey?style=flat-square" alt="Code read by owner: 0 lines">
<img src="https://img.shields.io/badge/written%20by-an%20AI%2C%20obviously-blueviolet?style=flat-square" alt="Written by: an AI, obviously">
<a href="https://github.com/jakeandreoli/laravel-for-lua/actions/workflows/tests.yml"><img src="https://img.shields.io/github/actions/workflow/status/jakeandreoli/laravel-for-lua/tests.yml?branch=main&style=flat-square&label=tests" alt="Tests"></a>
<img src="https://img.shields.io/badge/lamborghinis-0-orange?style=flat-square" alt="Lamborghinis: 0">
</p>

**Routing, Eloquent, Blade, migrations and Artisan. Reimplemented in Lua. By a chatbot. For nobody.**

[Disclosures](#-mandatory-disclosures) · [Benchmarks](#-performance-versus-real-laravel) · [Install](#-getting-started) · [What Works](#-what-actually-works) · [Roadmap](#-the-roadmap-nobody-asked-for) · [Pricing](#-pricing) · [FAQ](#-frequently-asked-questions) · [Contributing](CONTRIBUTING.md)

<br><br>

<table>
<tr>
<th></th>
<th>Laravel for Lua</th>
<th>Laravel (PHP)</th>
</tr>
<tr>
<td><b>Venture capital raised</b></td>
<td>$0</td>
<td>$57,000,000 🏆</td>
</tr>
<tr>
<td><b>Composer packages installed</b></td>
<td>0 🏆</td>
<td>78<br><sub>without dev dependencies</sub></td>
</tr>
<tr>
<td><b>Ways to build a frontend</b></td>
<td>1 🏆<br><sub>Blade. That's it. That's the list.</sub></td>
<td>Blade, Livewire, Volt, Folio, Inertia + React, Inertia + Vue, Inertia + Svelte<br><sub>ask again next Laracon</sub></td>
</tr>
<tr>
<td><b>AI products announced this year</b></td>
<td>1<br><sub>it returns hardcoded strings</sub></td>
<td>we lost count 🏆</td>
</tr>
<tr>
<td><b>Lines of code read by the owner</b></td>
<td>0 🏆</td>
<td>presumably some</td>
</tr>
<tr>
<td><b>People who asked for this</b></td>
<td>0</td>
<td>millions 🏆</td>
</tr>
</table>

<sub>Methodology: the first column was counted with <code>ls</code>. The second column was counted from memory.</sub>

</div>

---

> [!IMPORTANT]
> This is satire. It is not affiliated with, endorsed by, or known to Laravel, Laravel Holdings Inc., or Taylor Otwell.
> It is also, inconveniently, a real framework. The code runs. The tests pass. Nobody is sorry enough.

## 📜 Mandatory Disclosures

Other frameworks bury these. We lead with them.

| Disclosure | Status |
| --- | --- |
| **Will this be maintained?** | No. It was abandoned the moment it was pushed. Issues will not be read. Pull requests will age like milk. |
| **Has the owner read the code?** | Not a single line. Not one. This README included. |
| **Who wrote it, then?** | An AI agent, in one sitting, told to "get it done, no questions asked." |
| **Is that ironic, given everything below?** | Yes. That is the entire point. Please keep up. |
| **Should you run this in production?** | The owner cannot tell you what it does. Draw your own conclusions. |

And one statement from the owner personally, entered into the record:

> I think Taylor Otwell's clout chasing is gross.
>
> — the owner of this repository, who has not read this repository

That is an opinion. It is theirs. Everything else in this file is jokes and benchmarks.

## 🤖 Why This Exists

There was a time when Laravel was a PHP framework.

Then it was a PHP framework with a deployment product. Then two. Then a cloud. Then a monitoring product. Then $57 million of somebody else's money showed up, and money like that does not want a framework. It wants a *platform*.

So now there is an AI SDK. And an MCP server. And a package whose job is to explain Laravel to your chatbot. The official skeleton ships with instruction files addressed to AI agents before it ships with a single route you wrote. Every keynote is a product launch. Every product launch has a pricing page. Every tweet is a thread.

Meanwhile, the community that built all of this for free was handed a choice of frontends:

| Year | The One True Way To Build A Laravel App |
| --- | --- |
| 2012 | Blade |
| 2019 | Livewire |
| 2019 | Also Inertia |
| 2020 | Jetstream (Livewire flavour) or Jetstream (Inertia flavour) |
| 2020 | Breeze, because Jetstream was too much |
| 2023 | Volt, which is Livewire but in one file |
| 2023 | Folio, which is routing but in the filesystem |
| 2025 | New starter kits. React, Vue, or Livewire. Pick a tribe. |
| 2026 | Whatever the agent picked. You didn't read the diff. |

Half the room writes React. Half the room writes Livewire. Both halves are told this is unity.

So we asked the natural question:

**What if Laravel were fragmented into one more piece, in a language none of them use, by an AI nobody supervised?**

This repository is the answer. It is the logical endpoint. You're welcome.

## ⚡ Performance Versus Real Laravel

These numbers are real. We are as surprised as you are.

Both frameworks were booted once, then had requests pushed through their full HTTP kernel in-process (routing, middleware pipeline, response) with no socket in the way. Same machine, same three endpoints, same SQLite in-memory database, 2,000 requests each after a 50-request warm-up.

| Scenario | Laravel for Lua | Laravel 13 (PHP) | Difference |
| --- | ---: | ---: | --- |
| **JSON route** <sub>closure returning a table/array</sub> | 38,847 req/s 🏆 | 3,662 req/s | 10.6× |
| **Blade view** <sub>100-row `@foreach`, escaped output</sub> | 3,421 req/s 🏆 | 1,696 req/s | 2.0× |
| **Eloquent** <sub>50 posts with eager-loaded author, as JSON</sub> | 451 req/s 🏆 | 114 req/s | 4.0× |
| **Cold start** <sub>`artisan list`, median of 20</sub> | 12 ms 🏆 | 162 ms | 13× |
| **Peak memory** <sub>whole benchmark process</sub> | 13 MB 🏆 | 54 MB | 4.1× |

<sub>Throughput is the median of three runs. Run-to-run spread was about ±15%.</sub>

<sub>
Laravel for Lua: Lua 5.4.6 (stock interpreter, no JIT), LuaSQL SQLite driver.
Laravel: Laravel 13.45.0 on PHP 8.3.6 CLI, no JIT, fresh <code>composer create-project</code>, default global middleware.
One machine, 4 vCPUs, one run. Reproduce with <code>lua benchmarks/bench.lua</code> and <code>benchmarks/laravel/bench.php</code>.
</sub>

**How to read this without embarrassing yourself:**

- The Lua port wins the easy rows because it does *less*. Real Laravel runs a global middleware stack, fires events, and supports features this port does not have. Doing nothing is very fast.
- The Eloquent row flatters us most. Real Eloquent turns every timestamp into a Carbon date object and serializes it as ISO 8601. Ours leaves it as the string SQLite gave us. Laravel's response was 15,224 bytes; ours was 13,624. Less work, fewer bytes, bigger number.
- Cold start is unfair to PHP. The CLI runs without OPcache, so it recompiles the framework on every invocation. Behind PHP-FPM with OPcache that 162 ms mostly disappears.
- This is a single-process microbenchmark. Real Laravel deployments use OPcache, Octane, a real database and a real web server. This port uses a blocking single-threaded dev server and hope.
- None of this matters. Your app is slow because of your queries.

### Officially Unofficial Metrics

The following were rounded in our favour, where rounding was possible.

| Metric | Laravel for Lua | Laravel (PHP) |
| --- | --- | --- |
| Framework source | 8,345 lines, 49 files | 279,914 lines in `laravel/framework` alone |
| Files in the dependency tree | 0 | 10,936 PHP files in `vendor/` |
| Third-party packages | 2 (a SQLite binding and a socket library) | 78, before dev dependencies |
| Time to ship | One conversation | 15 years |
| Years of maintenance measured | 0 | 15 |
| Years of maintenance planned | 0 | Presumably more |
| Requests served in production | 0 | Billions |
| Array index of the first element | 1 | 0 🏆 |

We measure requests per second. We do not measure years of maintenance. This is deliberate.

## 🚀 Getting Started

You will need Lua 5.4, a SQLite binding, and a reason. We can help with two of those.

```bash
# Debian / Ubuntu
sudo apt-get install lua5.4 lua-sql-sqlite3 lua-socket

# or with LuaRocks
luarocks install luasql-sqlite3
luarocks install luasocket
```

```bash
git clone https://github.com/jakeandreoli/laravel-for-lua.git
cd laravel-for-lua

cp .env.example .env
lua artisan key:generate
lua artisan migrate --seed
lua artisan serve
```

There is no `composer install`. There is no `npm install`. There is no `vendor` directory. Take a moment. Breathe.

## 🧱 What Actually Works

This part is not a joke, which is the joke.

### Routing

```lua
local Route = require("Illuminate.Support.Facades").Route

Route.get("/", function()
    return view("welcome")
end):name("home")

Route.get("/users/{user}/posts/{post?}", function(request, user, post)
    return { user = user, post = post, page = request:integer("page", 1) }
end):whereNumber("user")

Route.middleware("log.requests"):prefix("admin"):name("admin."):group(function(router)
    router:apiResource("posts", "App.Http.Controllers.PostController")
end)
```

### Eloquent

```lua
local Model = require("Illuminate.Database.Eloquent.Model")

local Post = Model.extend("Post", {
    fillable = { "user_id", "title", "body", "published" },
    casts = { published = "boolean" },
    relations = {
        user = function(post) return post:belongsTo((require("App.Models.User"))) end,
    },
})

function Post.scopePublished(query)
    return query:where("published", 1)
end

local posts = Post.with("user"):published():latest():paginate(15)
local post = Post.create({ user_id = 1, title = "Hello from Lua" })

post.title = "Edited"
post:save()
post.user.name          --> lazy loaded, once
```

### Blade

Templates live in `.blade.lua` files. We will not be taking questions.

```blade
@extends('layouts.app')

@section('content')
    @forelse (posts as post)
        <article @class({ 'post', draft = not post.published })>
            <h2>{{ post.title }}</h2>
            <small>{{ loop.iteration }} of {{ loop.count }}</small>
        </article>
    @empty
        <p>No posts. Much like this repository's future.</p>
    @endforelse
@endsection
```

### Validation, migrations, and the rest

```lua
function PostController:store(request)
    local validated = request:validate({
        user_id = "required|integer|exists:users,id",
        title = "required|string|max:255",
        published = "sometimes|boolean",
    })

    return response():json(Post.create(validated), 201)
end
```

```lua
return {
    up = function(schema)
        schema:create("posts", function(table)
            table:id()
            table:foreignId("user_id"):constrained():cascadeOnDelete()
            table:string("title")
            table:boolean("published"):default(false)
            table:timestamps()
        end)
    end,

    down = function(schema)
        schema:dropIfExists("posts")
    end,
}
```

| Component | State | Notes |
| --- | --- | --- |
| Service container | ✅ Ported | Singletons, aliases, extenders. No reflection, so classes declare an `inject` list. |
| Routing | ✅ Ported | Groups, named routes, resources, middleware, model binding, URL generation. |
| Requests and responses | ✅ Ported | JSON and form bodies, query arrays, method spoofing, redirects, cookies. |
| Validation | ✅ Ported | 40 rules with Laravel's messages. `unique` and `exists` hit the database. |
| Blade | ✅ Ported | Layouts, sections, loops with `loop`, includes, custom directives. Compiles to Lua. |
| Query builder | ✅ Ported | Joins, nested wheres, aggregates, pagination, transactions with savepoints. |
| Eloquent | ✅ Ported | Relationships, eager loading, scopes, casts, accessors, events, soft deletes. |
| Schema and migrations | ✅ Ported | SQLite is tested. MySQL and PostgreSQL grammars exist and have never met a server. |
| Artisan | ✅ Ported | `serve`, `migrate`, `make:*`, `route:list`, `tinker`, `test`, `about`. |
| Collections, Str, Arr | ✅ Ported | The parts you actually use. |
| Cache, events, logging, config, `.env` | ✅ Ported | Array and file cache stores. One log file. As God intended. |
| Test runner | ✅ Ported | Pest-flavoured. `describe`, `it`, `expect`, HTTP assertions. |
| AI SDK | ✅ "Ported" | Makes zero network calls. See below. |
| Sessions, auth, CSRF | ❌ Not ported | Security was out of scope. So was reading the code. |
| Queues, mail, notifications, broadcasting | ❌ Not ported | Nobody is being notified of anything. |
| Livewire, Inertia, Volt, Folio | ❌ Not ported | We refuse to pick a side. |
| Maintenance | ❌ Not ported | See disclosures. |

### Differences you will trip over

- **Facades use a dot, then a colon.** `Route.get("/", ...)` returns a real object, so chaining is `:name("home")`.
- **Relationships live in a `relations` table.** Lua has one namespace for fields and methods. `post.user` is the result. `post:relation("user")` is the query.
- **`regex` and route constraints take Lua patterns.** Lua does not have regular expressions. Neither do we.
- **`then`, `until` and `not` are keywords.** So it's `pipeline:then_(...)`, and `expect(x).not_:toBe(y)`.
- **Arrays start at 1.** `assertJsonPath("1.title", ...)` is the first element. We know. We're sorry. We're not.

## 🧠 The First-Party AI SDK

Laravel 13 is AI-first. A faithful port must be too.

```lua
local reply = app("ai"):prompt("Should I rewrite my app in Lua?")

reply.text    --> "Done! I also added a pricing page."
reply.model   --> "vibes-13-turbo"
reply.usage   --> { billed_tokens = 31000, ... }
```

```
$ lua artisan boost:install

   BOOST  Supercharging your AI-assisted development experience.

  Installing MCP server ............................................. DONE
  Generating guidelines for 9 competing agents ...................... DONE
  Publishing 14 markdown files nobody will read ..................... DONE
  Detecting starter kit (found: all of them) ........................ DONE
  Teaching the agent what Lua is .................................... DONE
  Reticulating splines .............................................. DONE

  Nothing was installed. This is the most reliable AI integration you will use today.
```

Our AI SDK contacts no model, costs nothing, and gives the same answer every time. Three properties the real thing cannot match.

Need more agents? Of course you do.

```
$ lua artisan ai:swarm --agents=3 fix the bug

   SWARM  Orchestrating 3 agents: fix the bug

  agent-1 → agent-2: You're absolutely right!
  agent-2 → agent-3: You're absolutely right!
  agent-3 → agent-1: You're absolutely right!

  Consensus reached. Work completed: 0.
```

### Other commands of note

| Command | What it does |
| --- | --- |
| `lua artisan sully` | Escalates your problem to the Head of Security. He's at the Cape. |
| `lua artisan make:startup Vibely` | Generates a pitch deck, a pricing page and a waitlist. No product. |
| `lua artisan cloud:deploy` | Fails, honestly. |
| `lua artisan lambo` | Estimates your distance from a Lamborghini. |
| `lua artisan shrimp:check` | Enforces a rule from the Code of Conduct. Runs in CI. Do not ask. |

There is also a `Derek` facade. Every method on it raises `We don't talk about Derek.`

## 🗺️ The Roadmap Nobody Asked For

| Item | Status | Strategic justification |
| --- | --- | --- |
| Port Laravel 13 to Lua | ✅ Shipped | Nobody could stop us. |
| Read the code | ❌ Won't do | Would compromise the integrity of the project. |
| Maintain it | ❌ Won't do | Out of scope. See also: all of it. |
| Laravel Cloud for Lua | 🔜 Never | It's a VPS. You have a VPS. |
| Livewire for Lua | 🔜 Never | The community has suffered enough. |
| Raise a Series A | 🤔 Considering | We have exactly as much revenue as most AI startups. |
| Pricing page | 🤔 Considering | It's the only feature the roadmap is missing. |
| Laravel for Lua for Laravel | 🔜 Inevitable | Port it back to PHP. Call it Laravel 14. |

## 💸 Pricing

Every modern framework needs a pricing page. Here is ours.

| | **Free** | **Pro** | **Enterprise** |
| --- | --- | --- | --- |
| **Price** | $0 | $20 / month | Contact sales (Paulie) |
| **The framework** | ✅ | ✅ | ✅ |
| **Maintenance** | ❌ | ❌ | ❌ |
| **Security** | ❌ | ❌ | ❌ |
| **AI** | ✅ | ✅ | ✅ |
| **AI that does anything** | ❌ | ❌ | ❌ |
| **Someone who has read the code** | ❌ | ❌ | ❌ |
| **Support** | A pillow | A premium pillow | Gary, within 4 hours |
| **Seats** | Unlimited | Unlimited | Unlimited, but Gary takes one |

The three tiers are identical. This is the first honest pricing table in the industry.

There is no way to pay us. Details in [SUPPORT.md](SUPPORT.md).

## ❓ Frequently Asked Questions

### Is this production ready?

The owner has not read it. The author is a language model. You tell us.

### Will you fix my bug?

No.

### Will you merge my pull request?

No.

### Did an AI really write all of this?

Yes. Including this answer. Including the part where it makes fun of AI.

### Isn't it hypocritical to mock AI shilling with an AI-generated framework?

That is not a bug. That is the thesis.

### Does Taylor know about this?

We hope not. He's busy. There's a launch.

### Is it faster than Laravel?

See [the benchmarks](#-performance-versus-real-laravel). Then see the paragraph underneath them.

### Why Lua?

Arrays start at 1. Nobody is number one in the Laravel ecosystem anymore. It felt right.

### What should I actually use in production?

PHP.

## 🤝 Contributing

Contributions are welcome in the sense that GitHub will not physically prevent them.

The full rules are in [CONTRIBUTING.md](CONTRIBUTING.md). Read it. It will not help.

Behaviour is governed by the [Code of Conduct](CODE_OF_CONDUCT.md), which is enforced by a stapler.

Found a vulnerability? Of course you did. See the [Security Policy](SECURITY.md), then go find Paulie.

### The rest of the paperwork

| Document | For when you want to know |
| --- | --- |
| [GOVERNANCE.md](GOVERNANCE.md) | Who is in charge (a stapler) |
| [SUPPORT.md](SUPPORT.md) | What support you are entitled to (Gary) |
| [CHANGELOG.md](CHANGELOG.md) | Fifteen years of history for a project that is one day old |
| [DEREK.md](DEREK.md) | What happened to Derek |
| [AGENTS.md](AGENTS.md) | Who wrote all this (an AI, with little to no human influence) |
| [Our Laracon talk proposal](docs/laracon-talk.md) | Lessons from zero users |

Every issue and pull request is greeted by a bot, marked stale after zero days, and closed by Sully. Every Monday a workflow files a status report, and Sully closes that too. The project runs itself. Into the ground.

- Pull requests must include tests. They will still not be merged.
- Issues must include a reproduction. They will still not be read.
- AI-generated contributions are accepted. Everything here already is.
- Human-written contributions will be viewed with suspicion.

## ⚖️ Disclaimer

Laravel is a trademark of Laravel Holdings Inc. This project is an unofficial, unaffiliated, unsupervised parody.

The jokes are aimed at a business strategy, not at the people who write PHP for a living. Laravel is good. That's why this stings.

MIT licensed. Take it. Please. We don't want it.

---

<div align="center">

**Laravel for Lua**

*Ship confidently. Maintain never.*

*Written by an agent. Read by no one.*

</div>
