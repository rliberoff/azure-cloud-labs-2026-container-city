#!/usr/bin/env dotnet
// traffic-jam.cs — load + census tool for Container City.
// .NET 10 file-based app: no project, no NuGet. Run it with `dotnet run`.
//
//   jam     Hammer /api/traffic with N concurrent workers for S seconds and report
//           which replicas answered ("backup arrived").
//           dotnet run tools/traffic-jam.cs -- jam --url https://hud... --seconds 90 --concurrency 120
//
//   census  Send N requests to /api/whoami and show the % per revision
//           (perfect for a 90/10 traffic split).
//           dotnet run tools/traffic-jam.cs -- census --url https://hud... --requests 200

#:property PublishAot=false

using System.Collections.Concurrent;
using System.Diagnostics;
using System.Net.Http.Json;
using System.Text.Json;

const string Pink = "\u001b[95m", Cyan = "\u001b[96m", Yellow = "\u001b[93m", Dim = "\u001b[2m", Reset = "\u001b[0m";

if (args.Length == 0 || args[0] is not ("jam" or "census"))
{
    Console.WriteLine("usage: dotnet run tools/traffic-jam.cs -- jam --url <hud> [--seconds 60] [--concurrency 100] [--ms 400]");
    Console.WriteLine("       dotnet run tools/traffic-jam.cs -- census --url <hud> [--requests 200] [--workers 20]");
    return 2;
}

var options = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
for (var i = 1; i + 1 < args.Length; i += 2) options[args[i].TrimStart('-')] = args[i + 1];
string Opt(string name, string fallback) => options.TryGetValue(name, out var v) ? v : fallback;

var url = Opt("url", "").TrimEnd('/');
if (url.Length == 0) { Console.WriteLine("--url is required"); return 2; }

using var http = new HttpClient(new SocketsHttpHandler { MaxConnectionsPerServer = 1000, PooledConnectionLifetime = TimeSpan.FromSeconds(2) })
{
    Timeout = TimeSpan.FromSeconds(15),
};
http.DefaultRequestHeaders.CacheControl = new() { NoCache = true };

return args[0] == "jam"
    ? await Jam(int.Parse(Opt("seconds", "60")), int.Parse(Opt("concurrency", "100")), int.Parse(Opt("ms", "400")))
    : await Census(int.Parse(Opt("requests", "200")), int.Parse(Opt("workers", "20")));

async Task<int> Jam(int seconds, int concurrency, int ms)
{
    var target = $"{url}/api/traffic?ms={ms}";
    var clock = Stopwatch.StartNew();
    var stopAt = TimeSpan.FromSeconds(seconds);
    var replicas = new ConcurrentDictionary<string, double>();
    long ok = 0, err = 0;

    Console.WriteLine($"{Pink}TRAFFIC JAM{Reset} → {target}  ({concurrency} workers, {seconds}s)");

    var workers = Enumerable.Range(0, concurrency).Select(_ => Task.Run(async () =>
    {
        while (clock.Elapsed < stopAt)
        {
            try
            {
                var data = await http.GetFromJsonAsync<JsonElement>(target);
                Interlocked.Increment(ref ok);
                var replica = data.TryGetProperty("replica", out var r) ? r.GetString() ?? "?" : "?";
                replicas.TryAdd(replica, clock.Elapsed.TotalSeconds);
            }
            catch
            {
                Interlocked.Increment(ref err);
            }
        }
    })).ToArray();

    var seen = 0;
    var all = Task.WhenAll(workers);
    while (!all.IsCompleted)
    {
        await Task.WhenAny(all, Task.Delay(3000));
        var elapsed = clock.Elapsed.TotalSeconds;
        var n = replicas.Count;
        Console.WriteLine($"  {elapsed,5:0}s  ok={Interlocked.Read(ref ok),-6} err={Interlocked.Read(ref err),-4} " +
                          $"rps={Interlocked.Read(ref ok) / Math.Max(elapsed, 0.001),6:0.0}  replicas seen={Yellow}{n}{Reset} {new string('▮', n)}");
        if (n > seen)
        {
            if (seen > 0) Console.WriteLine($"  {Cyan}KEDA: Things are getting busy… backup arrived (+{n - seen}){Reset}");
            seen = n;
        }
    }

    Console.WriteLine($"\n{Pink}Replicas that answered:{Reset}");
    foreach (var (name, t0) in replicas.OrderBy(kv => kv.Value)) Console.WriteLine($"  +{t0,5:0}s  {name}");
    return 0;
}

async Task<int> Census(int requests, int workers)
{
    var target = $"{url}/api/whoami";
    var counts = new ConcurrentDictionary<string, int>();
    var vehicles = new ConcurrentDictionary<string, string>();
    var errors = 0;

    await Parallel.ForEachAsync(Enumerable.Range(0, requests), new ParallelOptions { MaxDegreeOfParallelism = workers }, async (_, ct) =>
    {
        try
        {
            var data = await http.GetFromJsonAsync<JsonElement>(target, ct);
            var revision = data.GetProperty("revision").GetString() ?? "?";
            counts.AddOrUpdate(revision, 1, (_, c) => c + 1);
            vehicles[revision] = data.TryGetProperty("vehicle", out var v) ? v.GetString() ?? "" : "";
        }
        catch
        {
            Interlocked.Increment(ref errors);
        }
    });

    var total = Math.Max(1, counts.Values.Sum());
    Console.WriteLine($"{Pink}TRAFFIC CENSUS{Reset} · {total} requests → {target}  {Dim}(errors: {errors}){Reset}");
    foreach (var (revision, n) in counts.OrderByDescending(kv => kv.Value))
    {
        var pct = 100.0 * n / total;
        Console.WriteLine($"  {revision,-18} {pct,5:0.0}%  {Yellow}{new string('█', (int)(pct / 2))}{Reset}  {Dim}{vehicles[revision]}{Reset}");
    }
    return 0;
}
