// HUD — public face of Container City (external ingress).
//
// Shows which revision / replica answered you, your current "vehicle" (env var)
// and the wanted level, which comes from the internal DISPATCH service
// (http://dispatch — service-to-service inside the environment).
//
// Env vars
//   DISPATCH_URL     default http://dispatch
//   VEHICLE          name shown in the HUD (change it -> new revision)
//   THEME            night | sunset (revision A/B look)
//   CRASH_ON_START   "true" -> the container dies on boot (Mission failed demo)

static string Env(string name, string fallback) =>
    Environment.GetEnvironmentVariable(name) is { Length: > 0 } value ? value : fallback;

var appName = Env("CONTAINER_APP_NAME", "hud");
var revision = Env("CONTAINER_APP_REVISION", "hud--local");
var replica = Env("CONTAINER_APP_REPLICA_NAME", "hud--local-replica");
var dispatchUrl = Env("DISPATCH_URL", "http://dispatch").TrimEnd('/');
var vehicle = Env("VEHICLE", "Sedán gris de alquiler");
var theme = Env("THEME", "night");

const string SwaggerUiHtml = """
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Container City HUD - Swagger UI</title>
  <link rel="stylesheet" href="https://unpkg.com/swagger-ui-dist@5/swagger-ui.css">
  <style>
    body { margin: 0; background: #fafafa; }
  </style>
</head>
<body>
  <div id="swagger-ui"></div>
  <script src="https://unpkg.com/swagger-ui-dist@5/swagger-ui-bundle.js"></script>
  <script>
    window.onload = () => {
      window.ui = SwaggerUIBundle({
        url: '/swagger/v1/swagger.json',
        dom_id: '#swagger-ui',
        deepLinking: true,
        presets: [SwaggerUIBundle.presets.apis, SwaggerUIBundle.SwaggerUIStandalonePreset],
        layout: 'BaseLayout'
      });
    };
  </script>
</body>
</html>
""";

if (string.Equals(Env("CRASH_ON_START", ""), "true", StringComparison.OrdinalIgnoreCase))
{
    Console.WriteLine("WASTED: CRASH_ON_START=true -> this revision refuses to start.");
    Console.WriteLine("Hint: check 'az containerapp logs show --type console' and roll back the traffic.");
    return 1;
}

var builder = WebApplication.CreateBuilder(args);
builder.Services.AddHttpClient("dispatch", c =>
{
    c.BaseAddress = new Uri(dispatchUrl + "/");
    c.Timeout = TimeSpan.FromSeconds(5);
});

var app = builder.Build();
app.UseDefaultFiles();
app.UseStaticFiles();

app.MapGet("/healthz", () => new { ok = true });

app.MapGet("/api/whoami", () => new { app = appName, revision, replica, vehicle, theme });

// Slow-ish endpoint used by tools/traffic-jam.cs to raise HTTP concurrency.
app.MapGet("/api/traffic", async (int? ms, CancellationToken ct) =>
{
    await Task.Delay(Math.Clamp(ms ?? 400, 0, 5000), ct);
    return new { revision, replica };
});

app.MapGet("/api/status", (IHttpClientFactory http, CancellationToken ct) =>
    CallDispatch(http, HttpMethod.Get, "status", ct));

app.MapGet("/api/call-a-friend", async (IHttpClientFactory http, CancellationToken ct) =>
{
    var (friend, error) = await Dispatch(http, HttpMethod.Get, "ping", ct);
    return error ?? Results.Json(new { caller = replica, url = dispatchUrl, friend });
});

app.MapPost("/api/heist", (int? count, IHttpClientFactory http, CancellationToken ct) =>
    CallDispatch(http, HttpMethod.Post, $"heist?count={Math.Clamp(count ?? 300, 1, 1000)}", ct));

app.MapGet("/swagger/v1/swagger.json", () => Results.Json(CreateOpenApiDocument(), statusCode: 200));

app.MapGet("/swagger", () => Results.Text(SwaggerUiHtml, "text/html; charset=utf-8"));

app.Run();
return 0;

// --------------------------------------------------------------------------------- helpers
static object CreateOpenApiDocument() => new
{
    openapi = "3.0.1",
    info = new
    {
        title = "Container City HUD API",
        version = "v1",
        description = "Public API exposed by the HUD application."
    },
    servers = new[] { new { url = "/" } },
    paths = new Dictionary<string, object>
    {
        ["/healthz"] = new
        {
            get = new
            {
                summary = "Check application health",
                responses = Responses("Health status")
            }
        },
        ["/api/whoami"] = new
        {
            get = new
            {
                summary = "Identify the app, revision, replica and theme",
                responses = Responses("Application identity")
            }
        },
        ["/api/traffic"] = new
        {
            get = new
            {
                summary = "Generate controlled HTTP load",
                parameters = new[]
                {
                    QueryParameter("ms", "integer", "Delay in milliseconds, from 0 to 5000.", false)
                },
                responses = Responses("Traffic response")
            }
        },
        ["/api/status"] = new
        {
            get = new
            {
                summary = "Get Service Bus queue status",
                responses = Responses("Wanted level and queue state")
            }
        },
        ["/api/call-a-friend"] = new
        {
            get = new
            {
                summary = "Call the internal dispatch application",
                responses = Responses("Dispatch response or 502 if dispatch is unavailable")
            }
        },
        ["/api/heist"] = new
        {
            post = new
            {
                summary = "Create jobs in the Service Bus queue",
                parameters = new[]
                {
                    QueryParameter("count", "integer", "Number of jobs, from 1 to 1000.", false)
                },
                responses = Responses("Heist creation response")
            }
        }
    }
};

static object QueryParameter(string name, string type, string description, bool required) => new
{
    name,
    @in = "query",
    required,
    description,
    schema = new { type }
};

static Dictionary<string, object> Responses(string successDescription) => new()
{
    ["200"] = new
    {
        description = successDescription,
        content = new Dictionary<string, object>
        {
            ["application/json"] = new { schema = new { type = "object" } }
        }
    }
};

static async Task<IResult> CallDispatch(IHttpClientFactory http, HttpMethod method, string path, CancellationToken ct)
{
    var (body, error) = await Dispatch(http, method, path, ct);
    return error ?? Results.Json(body);
}

static async Task<(System.Text.Json.JsonElement Body, IResult? Error)> Dispatch(
    IHttpClientFactory http, HttpMethod method, string path, CancellationToken ct)
{
    try
    {
        using var response = await http.CreateClient("dispatch").SendAsync(new HttpRequestMessage(method, path), ct);
        response.EnsureSuccessStatusCode();
        var body = await response.Content.ReadFromJsonAsync<System.Text.Json.JsonElement>(ct);
        return (body, null);
    }
    catch (Exception ex) when (ex is HttpRequestException or TaskCanceledException or System.Text.Json.JsonException)
    {
        return (default, Results.Json(new { detail = $"Dispatch is not answering: {ex.Message}" }, statusCode: 502));
    }
}
