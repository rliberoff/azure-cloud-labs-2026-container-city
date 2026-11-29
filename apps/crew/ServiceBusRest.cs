// ServiceBusRest — a tiny Azure Service Bus client over the REST API (HTTPS + SAS),
// so the apps need no NuGet packages and build in seconds.
//
// The same file lives in apps/dispatch and apps/crew: each app folder is its own
// build context for `az acr build`, so each one carries what it needs.
//
// In a real project use Azure.Messaging.ServiceBus (AMQP, batching, sessions...)
// and a managed identity instead of a connection string.

using System.Net;
using System.Net.Http.Headers;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Xml.Linq;

namespace ContainerCity;

public sealed record ServiceBusMessage(string Body, string MessageId, string LockToken);

public sealed class ServiceBusRest
{
    private readonly HttpClient http;
    private readonly Uri endpoint;      // https://<namespace>.servicebus.windows.net/
    private readonly string keyName;
    private readonly byte[] key;

    public ServiceBusRest(HttpClient http, string connectionString)
    {
        this.http = http;
        var parts = connectionString
            .Split(';', StringSplitOptions.RemoveEmptyEntries)
            .Select(p => p.Split('=', 2))
            .Where(kv => kv.Length == 2)
            .ToDictionary(kv => kv[0].Trim(), kv => kv[1].Trim(), StringComparer.OrdinalIgnoreCase);

        if (!parts.TryGetValue("Endpoint", out var ep) ||
            !parts.TryGetValue("SharedAccessKeyName", out var kn) ||
            !parts.TryGetValue("SharedAccessKey", out var k))
        {
            throw new ArgumentException("Invalid Service Bus connection string (Endpoint, SharedAccessKeyName and SharedAccessKey are required).");
        }

        var host = new Uri(ep.Replace("sb://", "https://", StringComparison.OrdinalIgnoreCase)).Host;
        endpoint = new Uri($"https://{host}/");
        keyName = kn;
        key = Encoding.UTF8.GetBytes(k);
    }

    /// <summary>Shared Access Signature for the namespace, valid for one hour.</summary>
    public string CreateSasToken(DateTimeOffset? now = null)
    {
        var resource = WebUtility.UrlEncode(endpoint.ToString().ToLowerInvariant());
        var expiry = ((now ?? DateTimeOffset.UtcNow).ToUnixTimeSeconds() + 3600).ToString();
        using var hmac = new HMACSHA256(key);
        var signature = Convert.ToBase64String(hmac.ComputeHash(Encoding.UTF8.GetBytes($"{resource}\n{expiry}")));
        return $"SharedAccessSignature sr={resource}&sig={WebUtility.UrlEncode(signature)}&se={expiry}&skn={keyName}";
    }

    private HttpRequestMessage Request(HttpMethod method, string path)
    {
        var request = new HttpRequestMessage(method, new Uri(endpoint, path));
        request.Headers.TryAddWithoutValidation("Authorization", CreateSasToken());
        return request;
    }

    /// <summary>Sends the bodies in batches of 100 messages. Returns how many were sent.</summary>
    public async Task<int> SendBatchAsync(string queue, IReadOnlyList<string> bodies, CancellationToken ct = default)
    {
        var sent = 0;
        foreach (var chunk in bodies.Chunk(100))
        {
            using var request = Request(HttpMethod.Post, $"{queue}/messages");
            var json = JsonSerializer.Serialize(chunk.Select(b => new { Body = b }));
            request.Content = new StringContent(json, Encoding.UTF8);
            request.Content.Headers.ContentType = new MediaTypeHeaderValue("application/vnd.microsoft.servicebus.json");
            using var response = await http.SendAsync(request, ct);
            response.EnsureSuccessStatusCode();
            sent += chunk.Length;
        }
        return sent;
    }

    /// <summary>Active messages in the queue (needs a SAS rule with Manage rights).</summary>
    public async Task<long> GetActiveMessageCountAsync(string queue, CancellationToken ct = default)
    {
        using var response = await http.SendAsync(Request(HttpMethod.Get, $"{queue}?api-version=2021-05"), ct);
        response.EnsureSuccessStatusCode();
        return ParseActiveMessageCount(await response.Content.ReadAsStringAsync(ct));
    }

    public static long ParseActiveMessageCount(string atomXml)
    {
        var doc = XDocument.Parse(atomXml);
        var node = doc.Descendants().FirstOrDefault(e => e.Name.LocalName == "ActiveMessageCount")
                   ?? doc.Descendants().FirstOrDefault(e => e.Name.LocalName == "MessageCount");
        return node is null ? 0 : long.Parse(node.Value);
    }

    /// <summary>Peek-lock the next message; null when the queue stays empty for <paramref name="timeoutSeconds"/>.</summary>
    public async Task<ServiceBusMessage?> ReceiveAsync(string queue, int timeoutSeconds = 5, CancellationToken ct = default)
    {
        using var response = await http.SendAsync(Request(HttpMethod.Post, $"{queue}/messages/head?timeout={timeoutSeconds}"), ct);
        if (response.StatusCode is HttpStatusCode.NoContent) return null;
        response.EnsureSuccessStatusCode();

        var broker = response.Headers.TryGetValues("BrokerProperties", out var values) ? values.First() : "{}";
        using var props = JsonDocument.Parse(broker);
        var messageId = props.RootElement.GetProperty("MessageId").GetString()!;
        var lockToken = props.RootElement.GetProperty("LockToken").GetString()!;
        return new ServiceBusMessage(await response.Content.ReadAsStringAsync(ct), messageId, lockToken);
    }

    /// <summary>Completes (deletes) a peek-locked message.</summary>
    public async Task CompleteAsync(string queue, ServiceBusMessage message, CancellationToken ct = default)
    {
        var path = $"{queue}/messages/{Uri.EscapeDataString(message.MessageId)}/{Uri.EscapeDataString(message.LockToken)}";
        using var response = await http.SendAsync(Request(HttpMethod.Delete, path), ct);
        response.EnsureSuccessStatusCode();
    }
}
