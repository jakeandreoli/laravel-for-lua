@extends('layouts.app')

@section('title', 'Laravel for Lua')

@section('content')
    <h1>Let's get <span>started</span>. Again. In Lua.</h1>
    <p>
        Laravel has an incredibly rich ecosystem. This is not part of it.
        You are looking at a Blade template compiled to Lua by a framework
        nobody asked for, written by an agent, reviewed by no one.
    </p>

    <ul>
        @foreach (features as feature => status)
            <li><b>{{ feature }}</b> <span>{{ status }}</span></li>
        @endforeach
    </ul>

    <p>Edit <code>routes/web.lua</code> and <code>resources/views/welcome.blade.lua</code> to begin.</p>

    <blockquote>{{ quote }}</blockquote>
@endsection

