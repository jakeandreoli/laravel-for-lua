<?php

// In-process kernel benchmark for real Laravel. Copy this file and
// list.blade.php into a fresh `composer create-project laravel/laravel`
// and run from that project's root:
//
//   php bench.php [iterations]
//
// Mirrors benchmarks/bench.lua: boot once, then push requests through the
// full HTTP kernel without a socket.

use Illuminate\Contracts\Http\Kernel;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Route;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Facades\View;

require __DIR__.'/vendor/autoload.php';

$iterations = (int) ($argv[1] ?? 2000);

putenv('APP_ENV=testing');
putenv('APP_DEBUG=false');
putenv('DB_CONNECTION=sqlite');
putenv('DB_DATABASE=:memory:');
putenv('LOG_CHANNEL=null');
putenv('SESSION_DRIVER=array');
putenv('CACHE_STORE=array');
$_ENV['APP_ENV'] = $_SERVER['APP_ENV'] = 'testing';
$_ENV['APP_DEBUG'] = $_SERVER['APP_DEBUG'] = 'false';
$_ENV['DB_CONNECTION'] = $_SERVER['DB_CONNECTION'] = 'sqlite';
$_ENV['DB_DATABASE'] = $_SERVER['DB_DATABASE'] = ':memory:';
$_ENV['LOG_CHANNEL'] = $_SERVER['LOG_CHANNEL'] = 'null';
$_ENV['SESSION_DRIVER'] = $_SERVER['SESSION_DRIVER'] = 'array';
$_ENV['CACHE_STORE'] = $_SERVER['CACHE_STORE'] = 'array';

$app = require __DIR__.'/bootstrap/app.php';
$kernel = $app->make(Kernel::class);
$kernel->bootstrap();

class BenchUser extends Model
{
    protected $table = 'bench_users';
    protected $guarded = [];
    protected $hidden = ['password', 'remember_token'];
}

class BenchPost extends Model
{
    protected $table = 'bench_posts';
    protected $guarded = [];
    protected $casts = ['published' => 'boolean'];

    public function user()
    {
        return $this->belongsTo(BenchUser::class, 'user_id');
    }
}

Schema::create('bench_users', function (Blueprint $table) {
    $table->id();
    $table->string('name');
    $table->string('email')->unique();
    $table->string('password')->nullable();
    $table->rememberToken();
    $table->timestamps();
});

Schema::create('bench_posts', function (Blueprint $table) {
    $table->id();
    $table->foreignId('user_id')->constrained('bench_users')->cascadeOnDelete();
    $table->string('title');
    $table->text('body')->nullable();
    $table->boolean('published')->default(false);
    $table->timestamps();
});

$user = BenchUser::create(['name' => 'Bench', 'email' => 'bench@example.com']);
for ($i = 1; $i <= 50; $i++) {
    BenchPost::create(['user_id' => $user->id, 'title' => "Post $i", 'body' => "Body $i", 'published' => true]);
}

$items = [];
for ($i = 1; $i <= 100; $i++) {
    $items[] = ['id' => $i, 'name' => "Item <$i>"];
}

View::addLocation(__DIR__);

Route::get('/_bench/json', fn () => ['pong' => true, 'framework' => 'Laravel', 'language' => 'PHP']);
Route::get('/_bench/blade', fn () => view('list', ['items' => $items]));
Route::get('/_bench/eloquent', fn () => BenchPost::with('user')->limit(50)->get());

$results = [];
foreach (['json', 'blade', 'eloquent'] as $scenario) {
    $uri = "/_bench/$scenario";
    $length = 0;
    for ($i = 0; $i < 50; $i++) {
        $request = Request::create($uri);
        $kernel->terminate($request, $kernel->handle($request));
    }

    gc_collect_cycles();
    $started = microtime(true);
    for ($i = 0; $i < $iterations; $i++) {
        $request = Request::create($uri);
        $response = $kernel->handle($request);
        if ($response->getStatusCode() !== 200) {
            fwrite(STDERR, $response->getContent());
            exit(1);
        }
        $length = strlen($response->getContent());
        $kernel->terminate($request, $response);
    }
    $elapsed = microtime(true) - $started;
    $results[$scenario] = [
        'requests_per_second' => (int) round($iterations / $elapsed),
        'ms_per_request' => round($elapsed / $iterations * 1000, 4),
        'response_bytes' => $length,
    ];
}

echo json_encode([
    'runtime' => 'PHP '.PHP_VERSION,
    'laravel' => app()->version(),
    'iterations' => $iterations,
    'memory_mb' => round(memory_get_peak_usage(true) / 1048576, 1),
    'results' => $results,
], JSON_PRETTY_PRINT).PHP_EOL;
