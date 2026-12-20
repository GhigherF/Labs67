using System.Net.Http.Json;

namespace HotelBooking;

public sealed class RemoteEventPublisher(
    IHttpClientFactory httpClientFactory,
    ILogger<RemoteEventPublisher> logger
) : IEventPublisher
{
    public async Task<EventPublishResult> PublishAsync(
        DomainEvent message,
        CancellationToken cancellationToken = default
    )
    {
        logger.LogInformation(
            "Publishing EventId={EventId} to the broker service",
            message.EventId
        );

        var client = httpClientFactory.CreateClient("broker-service");
        using var response = await client.PostAsJsonAsync(
            "/internal/events",
            message,
            cancellationToken
        );
        response.EnsureSuccessStatusCode();

        var result = await response.Content.ReadFromJsonAsync<EventPublishResult>(
            cancellationToken
        );
        return result
            ?? throw new InvalidOperationException("Broker service returned an empty publish result.");
    }
}
