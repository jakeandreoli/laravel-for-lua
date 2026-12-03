@extends('layouts.app')

@section('title', "418 I'm a teapot")

@section('content')
    <h1><span>418</span> &middot; No.</h1>
    <p>You asked about the shrimp.</p>
    <p>We do not discuss the shrimp. It is in the Code of Conduct. It is in the Contributing guide.
       It is, at this point, load-bearing.</p>
    <p>This incident has been reported to the stapler.</p>
    <blockquote>{{ exception.message }}</blockquote>
@endsection

@section('footer')
    Please leave.
@endsection
