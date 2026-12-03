<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>@yield('title', config('app.name', 'Laravel'))</title>
    <style>
        *, ::after, ::before { box-sizing: border-box; }
        body { margin: 0; min-height: 100vh; display: flex; align-items: center; justify-content: center;
               background: #0a0a0a; color: #ededec; font-family: ui-sans-serif, system-ui, sans-serif; }
        main { width: 100%; max-width: 44rem; padding: 2rem; }
        .card { background: #161615; border: 1px solid #3e3e3a; border-radius: .75rem; padding: 2.5rem; }
        h1 { margin: 0 0 .5rem; font-size: 1.5rem; font-weight: 600; }
        h1 span { color: #ff4433; }
        p { color: #a1a09a; line-height: 1.6; margin: .5rem 0; }
        ul { list-style: none; padding: 0; margin: 1.5rem 0; }
        li { padding: .6rem 0; border-top: 1px solid #262625; color: #a1a09a; display: flex; justify-content: space-between; }
        li b { color: #ededec; font-weight: 500; }
        code { background: #262625; padding: .15rem .4rem; border-radius: .25rem; font-size: .85em; color: #ff8a7a; }
        blockquote { margin: 1.5rem 0 0; padding-left: 1rem; border-left: 2px solid #ff4433; color: #a1a09a;
                     font-style: italic; white-space: pre-line; }
        footer { margin-top: 1.25rem; text-align: center; font-size: .8rem; color: #706f6c; }
    </style>
</head>
<body>
    <main>
        <div class="card">
            @yield('content')
        </div>
        <footer>
            @section('footer')
                Laravel v{{ app:version() }} ({{ _VERSION }})
            @show
        </footer>
    </main>
</body>
</html>
