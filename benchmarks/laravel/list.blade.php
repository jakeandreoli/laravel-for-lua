<ul>
@foreach ($items as $item)
    <li class="{{ $loop->first ? 'first' : '' }}">{{ $item['id'] }}: {{ $item['name'] }}</li>
@endforeach
</ul>
