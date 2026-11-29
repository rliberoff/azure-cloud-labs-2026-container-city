// CREW — background worker of Container City (no ingress).
//
// Pulls "heist" jobs from a Service Bus queue. KEDA (azure-servicebus scaler)
// adds crew members (replicas) when the queue grows and removes them, down
// to ZERO, when the cops are gone.

using System.Runtime.InteropServices;
using System.Text.Json;
using ContainerCity;

static string Env(string name, string fallback) =>
    Environment.GetEnvironmentVariable(name) is { Length: > 0 } value ? value : fallback;

var replica = Env("CONTAINER_APP_REPLICA_NAME", "local-crew");
var queue = Env("QUEUE_NAME", "heists");
var connection = Env("SERVICEBUS_CONNECTION", "");
var work = TimeSpan.FromSeconds(double.Parse(Env("WORK_SECONDS", "3"), System.Globalization.CultureInfo.InvariantCulture));

void Log(string message) => Console.WriteLine($"[{replica}] {message}");

if (connection.Length == 0)
{
    Log("WASTED: SERVICEBUS_CONNECTION is missing. Check your inventory (secrets).");
    return 1;
}

// Graceful scale-in: Container Apps sends SIGTERM before removing a replica.
using var stop = new CancellationTokenSource();
using var sigterm = PosixSignalRegistration.Create(PosixSignal.SIGTERM, ctx =>
{
    ctx.Cancel = true;
    Log("SIGTERM received (scale-in). Finishing current job...");
    stop.Cancel();
});
Console.CancelKeyPress += (_, e) => { e.Cancel = true; stop.Cancel(); };

using var http = new HttpClient { Timeout = TimeSpan.FromSeconds(30) };
var bus = new ServiceBusRest(http, connection);

Log("KEDA: Things are getting busy... a new crew member joins the job.");
var done = 0;

while (!stop.IsCancellationRequested)
{
    ServiceBusMessage? message;
    try
    {
        // one message at a time -> work spreads evenly across replicas
        message = await bus.ReceiveAsync(queue, timeoutSeconds: 5, stop.Token);
    }
    catch (OperationCanceledException) { break; }
    catch (HttpRequestException ex)
    {
        Log($"Radio silence from Service Bus: {ex.Message}. Retrying in 5 s.");
        await Task.Delay(TimeSpan.FromSeconds(5));
        continue;
    }

    if (message is null) continue;

    var (job, target) = ReadJob(message.Body);
    await Task.Delay(work);                      // "doing the job" (not cancelled: finish it)
    await bus.CompleteAsync(queue, message);
    done++;
    Log($"$$ job #{job} done at {target} (total by me: {done})");
}

Log($"Crew member disappears from the cops. Jobs done: {done}. See you, KEDA.");
return 0;

static (string Job, string Target) ReadJob(string body)
{
    try
    {
        using var doc = JsonDocument.Parse(body);
        var root = doc.RootElement;
        return (root.TryGetProperty("job", out var j) ? j.ToString() : "?",
                root.TryGetProperty("target", out var t) ? t.GetString() ?? "unknown" : "unknown");
    }
    catch (JsonException)
    {
        return ("?", "unknown");
    }
}
