<ul>
@foreach (items as item)
    <li class="{{ loop.first and 'first' or '' }}">{{ item.id }}: {{ item.name }}</li>
@endforeach
</ul>
