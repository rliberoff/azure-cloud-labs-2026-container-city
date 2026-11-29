// DISPATCH — internal API of Container City.
//
// Only reachable from inside the Container Apps environment (internal ingress).
// The HUD calls it at http://dispatch (service discovery by app name).
//
// Endpoints
//   GET  /healthz      -> probe
//   GET  /ping         -> "Call a friend": who answered (replica / revision)
//   GET  /status       -> queue depth + wanted level (0..5 stars)
//   POST /heist?count  -> enqueue N jobs on Service Bus (KEDA wakes up the crew)
//
// If SERVICEBUS_CONNECTION is not set, it runs in SIMULATED mode (in-memory
// queue that drains by itself) so you can rehearse the talk offline.

using System.Diagnostics;
using System.Text.Json;
using ContainerCity;

static string Env(string name, string fallback) =>
    Environment.GetEnvironmentVariable(name) is { Length: > 0 } value ? value : fallback;

var appName = Env("CONTAINER_APP_NAME", "dispatch");
var revision = Env("CONTAINER_APP_REVISION", "local");
var replica = Env("CONTAINER_APP_REPLICA_NAME", "local-replica");
var queue = Env("QUEUE_NAME", "heists");
var connection = Env("SERVICEBUS_CONNECTION", "");
var maxHeist = int.Parse(Env("MAX_HEIST", "1000"));
var mode = connection.Length > 0 ? "servicebus" : "simulated";

string[] targets =
[
    "Vice Bank", "Ocean Drive Jewels", "Leonida Casino", "Port Container 42",
    "Neon Arcade", "Flamingo Motel", "Starfish Marina", "Downtown ATM",
];
string[] radio =
[
    "10-4, I'm on my way.",
    "Copy that, the van is ready.",
    "No cops on this channel. Go ahead.",
    "Dispatch here. Traffic never left the environment.",
    "Same environment, same DNS. Easy ride.",
];

var builder = WebApplication.CreateBuilder(args);
builder.Services.AddHttpClient();
var app = builder.Build();

ServiceBusRest? bus = connection.Length > 0
    ? new ServiceBusRest(app.Services.GetRequiredService<IHttpClientFactory>().CreateClient(), connection)
    : null;
var simulated = new SimulatedQueue();
var depthCache = new DepthCache();

app.MapGet("/healthz", () => new { ok = true });

app.MapGet("/ping", () => new
{
    @from = appName,
    revision,
    replica,
    radio = radio[Random.Shared.Next(radio.Length)],
    mode,
});

app.MapGet("/status", async (CancellationToken ct) =>
{
    try
    {
        var active = bus is null ? simulated.Active : await depthCache.GetAsync(() => bus.GetActiveMessageCountAsync(queue, ct));
        return Results.Json(new { queue, active, wanted = WantedStars(active), mode, answered_by = replica });
    }
    catch (Exception ex) // keep the HUD alive even if the queue is unreachable
    {
        return Results.Json(new { detail = $"queue unreachable: {ex.Message}" }, statusCode: 503);
    }
});

app.MapPost("/heist", async (int? count, CancellationToken ct) =>
{
    var n = Math.Clamp(count ?? 300, 1, maxHeist);
    if (bus is null)
    {
        simulated.Add(n);
        return Results.Json(new { enqueued = n, mode });
    }

    var bodies = Enumerable.Range(1, n)
        .Select(i => JsonSerializer.Serialize(new { job = i, target = targets[Random.Shared.Next(targets.Length)] }))
        .ToList();
    var sent = await bus.SendBatchAsync(queue, bodies, ct);
    depthCache.Invalidate(); // force refresh on next /status
    return Results.Json(new { enqueued = sent, mode, queue });
});

app.Run();

static int WantedStars(long active) => active switch
{
    >= 400 => 5,
    >= 150 => 4,
    >= 50 => 3,
    >= 10 => 2,
    >= 1 => 1,
    _ => 0,
};

/// <summary>Offline mode: drains ~4 jobs/second, like a small crew would.</summary>
sealed class SimulatedQueue
{
    private readonly Lock gate = new();
    private readonly Stopwatch clock = Stopwatch.StartNew();
    private double level;
    private double last;

    private void Tick()
    {
        var now = clock.Elapsed.TotalSeconds;
        level = Math.Max(0, level - (now - last) * 4);
        last = now;
    }

    public void Add(int n) { lock (gate) { Tick(); level += n; } }

    public long Active { get { lock (gate) { Tick(); return (long)level; } } }
}

/// <summary>Caches the queue depth for 2 s so the HUD polling does not hammer the management API.</summary>
sealed class DepthCache
{
    private readonly Stopwatch age = new();
    private long value;

    public async Task<long> GetAsync(Func<Task<long>> fetch)
    {
        if (age.IsRunning && age.Elapsed < TimeSpan.FromSeconds(2)) return value;
        value = await fetch();
        age.Restart();
        return value;
    }

    public void Invalidate() => age.Reset();
}
