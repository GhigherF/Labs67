namespace HotelBooking;

public static class ComponentServiceRegistration
{
    public static void AddBrokerServices(IServiceCollection services)
    {
        services.AddSingleton<EventBroker>(provider => new EventBroker(
            "broker-1",
            provider.GetRequiredService<ILogger<EventBroker>>()
        ));
        services.AddSingleton<EventBroker>(provider => new EventBroker(
            "broker-2",
            provider.GetRequiredService<ILogger<EventBroker>>()
        ));
        services.AddSingleton<EventBrokerCluster>();
        services.AddSingleton<IHostedService>(provider =>
            provider.GetRequiredService<EventBrokerCluster>()
        );
        services.AddSingleton<EventLogSubscriber>();
        services.AddSingleton<BookingStateSubscriber>();
        services.AddSingleton<NotificationSubscriber>();
        services.AddSingleton<AnalyticsSubscriber>();
        services.AddSingleton<IControllableEventSubscriber>(provider =>
            provider.GetRequiredService<EventLogSubscriber>()
        );
        services.AddSingleton<IControllableEventSubscriber>(provider =>
            provider.GetRequiredService<BookingStateSubscriber>()
        );
        services.AddSingleton<IControllableEventSubscriber>(provider =>
            provider.GetRequiredService<NotificationSubscriber>()
        );
        services.AddSingleton<IControllableEventSubscriber>(provider =>
            provider.GetRequiredService<AnalyticsSubscriber>()
        );
        services.AddSingleton<EventSubscriberRegistry>();
    }
}

public static class ComponentEndpoints
{
    public static void MapNodes(WebApplication app)
    {
        app.MapGet("/api/nodes", (NodeCluster cluster) => Results.Ok(cluster.GetNodes()));

        app.MapGet(
            "/api/nodes/{nodeId:int}",
            (int nodeId, NodeCluster cluster) =>
            {
                var node = cluster.GetNode(nodeId);
                return node is null
                    ? Results.NotFound(new { message = $"Node {nodeId} not found." })
                    : Results.Ok(node);
            }
        );

        app.MapPost(
            "/api/nodes/elect",
            (NodeCluster cluster) =>
            {
                var result = cluster.ElectLeader();
                return result.Status == "FAILED"
                    ? Results.BadRequest(new { message = result.Error })
                    : Results.Ok(result);
            }
        );

        app.MapPost(
            "/api/nodes/{nodeId:int}/fail",
            (int nodeId, NodeCluster cluster) =>
            {
                try
                {
                    return Results.Ok(cluster.FailNode(nodeId));
                }
                catch (ArgumentException exception)
                {
                    return Results.BadRequest(new { message = exception.Message });
                }
            }
        );

        app.MapPost(
            "/api/nodes/{nodeId:int}/restore",
            (int nodeId, NodeCluster cluster) =>
            {
                try
                {
                    return Results.Ok(cluster.RestoreNode(nodeId));
                }
                catch (ArgumentException exception)
                {
                    return Results.BadRequest(new { message = exception.Message });
                }
            }
        );

        app.MapPost(
            "/api/nodes/{nodeId:int}/heartbeat",
            (int nodeId, NodeCluster cluster) =>
            {
                try
                {
                    var alive = cluster.CheckHeartbeat(nodeId);
                    return Results.Ok(new
                    {
                        nodeId,
                        alive,
                        state = alive == true ? "AVAILABLE" : "FAILED",
                    });
                }
                catch (ArgumentException exception)
                {
                    return Results.BadRequest(new { message = exception.Message });
                }
            }
        );

        app.MapPost(
            "/api/nodes/propose",
            (int proposerId, string proposalValue, NodeCluster cluster) =>
            {
                var result = cluster.ProposeValue(proposerId, proposalValue);
                return result.Status == "FAILED"
                    ? Results.BadRequest(new { message = result.Error })
                    : Results.Ok(result);
            }
        );

        app.MapGet(
            "/api/nodes/consensus",
            (NodeCluster cluster) => Results.Ok(cluster.GetClusterStatus())
        );

        app.MapGet(
            "/api/nodes/leader",
            (NodeCluster cluster) =>
            {
                var leaderId = cluster.GetLeaderId();
                return leaderId is int id
                    ? Results.Ok(new { leaderId, leaderName = $"Node {id}" })
                    : Results.Ok(new { leaderId = (int?)null, leaderName = "None" });
            }
        );
    }

    public static void MapBrokers(WebApplication app)
    {
        app.MapPost(
            "/internal/events",
            async (DomainEvent message, EventBrokerCluster brokers) =>
                Results.Ok(await brokers.PublishAsync(message))
        );

        app.MapGet(
            "/api/events/subscriptions",
            (EventSubscriberRegistry subscribers) => Results.Ok(subscribers.GetSubscriptions())
        );
        app.MapGet(
            "/api/events/received",
            (EventSubscriberRegistry subscribers) => Results.Ok(subscribers.GetReceivedEvents())
        );
        app.MapGet(
            "/api/events/deliveries",
            (EventBrokerCluster brokers) => Results.Ok(brokers.GetDeliveryReports())
        );
        app.MapGet(
            "/api/events/deliveries/{eventId:guid}",
            (Guid eventId, EventBrokerCluster brokers) =>
            {
                var report = brokers.GetDeliveryReport(eventId);
                return report is null
                    ? Results.NotFound(new { message = "Event not found." })
                    : Results.Ok(report);
            }
        );
        app.MapGet(
            "/api/brokers",
            (EventBrokerCluster brokers) => Results.Ok(brokers.GetBrokerStatuses())
        );
        app.MapPost(
            "/api/brokers/{brokerId}/availability",
            (string brokerId, AvailabilityRequest request, EventBrokerCluster brokers) =>
            {
                try
                {
                    return Results.Ok(
                        brokers.SetBrokerAvailability(brokerId, request.Available)
                    );
                }
                catch (ArgumentException exception)
                {
                    return Results.BadRequest(new { message = exception.Message });
                }
            }
        );
        app.MapGet(
            "/api/subscribers",
            (EventSubscriberRegistry subscribers) => Results.Ok(subscribers.GetSubscribers())
        );
        app.MapGet(
            "/api/subscribers/{name}",
            (string name, EventSubscriberRegistry subscribers) =>
            {
                var subscriber = subscribers
                    .GetSubscribers()
                    .FirstOrDefault(item =>
                        string.Equals(item.Name, name, StringComparison.OrdinalIgnoreCase)
                    );
                return subscriber is null
                    ? Results.NotFound(new { message = $"Subscriber not found: {name}" })
                    : Results.Ok(subscriber);
            }
        );
        app.MapPost(
            "/api/subscribers",
            (RegisterSubscriberRequest request, EventSubscriberRegistry subscribers) =>
            {
                try
                {
                    var subscriber = subscribers.RegisterRuntimeSubscriber(
                        request.Name,
                        request.EventTypes
                    );
                    return Results.Created(
                        $"/api/subscribers/{Uri.EscapeDataString(request.Name)}",
                        subscriber
                    );
                }
                catch (ArgumentException exception)
                {
                    return Results.BadRequest(new { message = exception.Message });
                }
            }
        );
        app.MapPut(
            "/api/subscribers/{name}/availability",
            (string name, AvailabilityRequest request, EventSubscriberRegistry subscribers) =>
            {
                try
                {
                    return Results.Ok(subscribers.SetAvailability(name, request.Available));
                }
                catch (ArgumentException exception)
                {
                    return Results.BadRequest(new { message = exception.Message });
                }
            }
        );
        app.MapPost(
            "/api/subscribers/{name}/fail-next",
            (string name, FailNextDeliveriesRequest request, EventSubscriberRegistry subscribers) =>
            {
                try
                {
                    return Results.Ok(
                        subscribers.FailNextDeliveries(name, request.Attempts)
                    );
                }
                catch (ArgumentException exception)
                {
                    return Results.BadRequest(new { message = exception.Message });
                }
            }
        );
        app.MapGet(
            "/api/analytics",
            (AnalyticsSubscriber analytics) => Results.Ok(analytics.GetStatistics())
        );
        app.MapGet(
            "/api/business/booking-states",
            (BookingStateSubscriber business) => Results.Ok(business.GetBookingStates())
        );
        app.MapGet(
            "/api/business/reserved-rooms",
            (BookingStateSubscriber business) => Results.Ok(business.GetReservedRooms())
        );
        app.MapGet(
            "/api/notifications",
            (NotificationSubscriber notifications) => Results.Ok(notifications.GetNotifications())
        );
    }
}

public sealed class ComponentProxyMiddleware(
    RequestDelegate next,
    IHttpClientFactory httpClientFactory,
    IConfiguration configuration,
    ILogger<ComponentProxyMiddleware> logger
)
{
    private static readonly HashSet<string> HopByHopHeaders = new(StringComparer.OrdinalIgnoreCase)
    {
        "Connection",
        "Keep-Alive",
        "Proxy-Authenticate",
        "Proxy-Authorization",
        "TE",
        "Trailer",
        "Transfer-Encoding",
        "Upgrade",
    };

    public async Task InvokeAsync(HttpContext context)
    {
        var clientName = GetClientName(context.Request.Path);
        if (clientName is null)
        {
            await next(context);
            return;
        }

        var baseAddress = configuration[
            clientName == "nodes-service" ? "NODES_SERVICE_URL" : "BROKER_SERVICE_URL"
        ];
        if (string.IsNullOrWhiteSpace(baseAddress))
            throw new InvalidOperationException($"URL for {clientName} is not configured.");

        var relativePath = $"{context.Request.Path}{context.Request.QueryString}";
        var target = new Uri(new Uri(baseAddress.TrimEnd('/') + "/"), relativePath.TrimStart('/'));
        using var request = new HttpRequestMessage(new HttpMethod(context.Request.Method), target);

        if (context.Request.ContentLength is > 0
            || context.Request.Headers.ContainsKey("Transfer-Encoding"))
        {
            request.Content = new StreamContent(context.Request.Body);
        }

        foreach (var header in context.Request.Headers)
        {
            if (header.Key.Equals("Host", StringComparison.OrdinalIgnoreCase)
                || HopByHopHeaders.Contains(header.Key))
                continue;

            if (!request.Headers.TryAddWithoutValidation(header.Key, header.Value.ToArray()))
                request.Content?.Headers.TryAddWithoutValidation(header.Key, header.Value.ToArray());
        }

        HttpResponseMessage response;
        try
        {
            response = await httpClientFactory.CreateClient(clientName).SendAsync(
                request,
                HttpCompletionOption.ResponseHeadersRead,
                context.RequestAborted
            );
        }
        catch (HttpRequestException exception)
        {
            logger.LogError(exception, "Downstream service {ServiceName} is unavailable", clientName);
            await WriteUnavailableResponse(context, clientName, "is unavailable");
            return;
        }
        catch (TaskCanceledException exception)
            when (!context.RequestAborted.IsCancellationRequested)
        {
            logger.LogError(exception, "Request to downstream service {ServiceName} timed out", clientName);
            await WriteUnavailableResponse(context, clientName, "request timed out");
            return;
        }

        using (response)
        {
            context.Response.StatusCode = (int)response.StatusCode;
            CopyHeaders(response.Headers, context.Response.Headers);
            CopyHeaders(response.Content.Headers, context.Response.Headers);
            context.Response.Headers.Remove("transfer-encoding");

            await response.Content.CopyToAsync(context.Response.Body, context.RequestAborted);
        }

    }

    private static Task WriteUnavailableResponse(
        HttpContext context,
        string serviceName,
        string reason
    )
    {
        context.Response.StatusCode = StatusCodes.Status503ServiceUnavailable;
        return context.Response.WriteAsJsonAsync(new
        {
            error = $"Downstream service {serviceName} {reason}.",
            service = serviceName,
        });
    }

    private static string? GetClientName(PathString path)
    {
        if (path.Equals("/api/nodes", StringComparison.OrdinalIgnoreCase)
            || path.StartsWithSegments("/api/nodes"))
            return "nodes-service";

        if (path.Equals("/api/brokers", StringComparison.OrdinalIgnoreCase)
            || path.StartsWithSegments("/api/brokers")
            || path.StartsWithSegments("/api/events")
            || path.StartsWithSegments("/api/subscribers")
            || path.Equals("/api/analytics", StringComparison.OrdinalIgnoreCase)
            || path.StartsWithSegments("/api/business/booking-states")
            || path.StartsWithSegments("/api/business/reserved-rooms")
            || path.Equals("/api/notifications", StringComparison.OrdinalIgnoreCase))
            return "broker-service";

        return null;
    }

    private static void CopyHeaders(
        IEnumerable<KeyValuePair<string, IEnumerable<string>>> source,
        IHeaderDictionary destination
    )
    {
        foreach (var header in source)
        {
            if (!HopByHopHeaders.Contains(header.Key))
                destination[header.Key] = header.Value.ToArray();
        }
    }
}
