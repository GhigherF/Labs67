using System.Collections.Concurrent;
using HotelBooking;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.Sqlite;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddEndpointsApiExplorer();
builder.Services.AddOpenApi();

var component = builder.Configuration["HOTEL_COMPONENT"] ?? "api";
if (component == "nodes")
{
    builder.Services.AddSingleton<NodeCluster>();
    var nodesApp = builder.Build();
    ComponentEndpoints.MapNodes(nodesApp);
    await nodesApp.RunAsync();
    return;
}

if (component == "brokers")
{
    ComponentServiceRegistration.AddBrokerServices(builder.Services);
    var brokersApp = builder.Build();
    brokersApp.Services.GetRequiredService<EventSubscriberRegistry>().RegisterDefaults();
    ComponentEndpoints.MapBrokers(brokersApp);
    await brokersApp.RunAsync();
    return;
}

if (component != "api")
    throw new InvalidOperationException($"Unknown HOTEL_COMPONENT value: {component}");

builder.Services.AddSingleton<BookingService>();
builder.Services.AddHttpClient("nodes-service", client =>
{
    client.BaseAddress = new Uri(
        builder.Configuration["NODES_SERVICE_URL"] ?? "http://hotel-nodes:8080"
    );
    client.Timeout = TimeSpan.FromSeconds(5);
}
);
builder.Services.AddHttpClient("broker-service", client =>
{
    client.BaseAddress = new Uri(
        builder.Configuration["BROKER_SERVICE_URL"] ?? "http://hotel-brokers:8080"
    );
    client.Timeout = TimeSpan.FromSeconds(5);
}
);
builder.Services.AddTransient<IEventPublisher, RemoteEventPublisher>();

var app = builder.Build();

app.MapGet(
    "/api/database/status",
    (BookingService service) =>
    {
        return Results.Ok(service.GetDatabaseStatus());
    }
);

app.MapPost(
    "/api/database/primary",
    (AvailabilityRequest request, BookingService service) =>
    {
        try
        {
            service.SetPrimaryAvailable(request.Available);
            return Results.Ok(service.GetDatabaseStatus());
        }
        catch (Exception ex)
        {
            return Results.BadRequest(new { error = ex.Message });
        }
    }
);

app.MapPost(
    "/api/database/replica",
    (AvailabilityRequest request, BookingService service) =>
    {
        try
        {
            service.SetReplicaAvailable(request.Available);
            return Results.Ok(service.GetDatabaseStatus());
        }
        catch (Exception ex)
        {
            return Results.BadRequest(new { error = ex.Message });
        }
    }
);

if (app.Environment.IsDevelopment())
{
    app.MapOpenApi();
}

app.UseHttpsRedirection();

int nextClientId = 0;

var connectedClients = new ConcurrentDictionary<int, string>();

app.Use(
    async (context, next) =>
    {
        var logger = context.RequestServices.GetRequiredService<ILogger<Program>>();

        const string clientCookieName = "ClientId";

        int clientId;
        bool isNewClient = false;

        if (
            context.Request.Cookies.TryGetValue(clientCookieName, out var clientIdValue)
            && int.TryParse(clientIdValue, out clientId)
            && clientId > 0
        ) { }
        else
        {
            clientId = Interlocked.Increment(ref nextClientId);
            isNewClient = true;

            context.Response.Cookies.Append(
                clientCookieName,
                clientId.ToString(),
                new CookieOptions
                {
                    HttpOnly = true,
                    IsEssential = true,
                    SameSite = SameSiteMode.Lax,
                }
            );
        }

        var clientName = $"Client-{clientId}";

        if (connectedClients.TryAdd(clientId, clientName))
        {
            isNewClient = true;
        }

        context.Items["ClientId"] = clientId;
        context.Items["ClientName"] = clientName;

        var clientIp = context.Connection.RemoteIpAddress?.ToString() ?? "Unknown IP";

        var userAgent = context.Request.Headers.UserAgent.ToString();

        var operation = $"{context.Request.Method} {context.Request.Path}";

        if (isNewClient)
        {
            logger.LogInformation("==================================================");

            logger.LogInformation(
                "[CLIENT CONNECTED] {ClientName} | Client ID: {ClientId} | IP: {ClientIp}",
                clientName,
                clientId,
                clientIp
            );

            logger.LogInformation("[CLIENT CONNECTED] User-Agent: {UserAgent}", userAgent);

            logger.LogInformation("==================================================");
        }

        logger.LogInformation(
            "[{Time:HH:mm:ss.fff}] {ClientName} -> START | Operation: {Operation} | Task: {TaskId} | Thread: {ThreadId}",
            DateTime.Now,
            clientName,
            operation,
            Task.CurrentId?.ToString() ?? "N/A",
            Environment.CurrentManagedThreadId
        );

        try
        {
            var delayMs = int.TryParse(builder.Configuration["MIDDLEWARE_DELAY_MS"], out var d) ? d : 3000;
            if (delayMs > 0)
                await Task.Delay(delayMs);
            await next(context);
        }
        finally
        {
            logger.LogInformation(
                "[{Time:HH:mm:ss.fff}] {ClientName} -> END | Operation: {Operation} | Task: {TaskId} | Thread: {ThreadId} | Status: {StatusCode}",
                DateTime.Now,
                clientName,
                operation,
                Task.CurrentId?.ToString() ?? "N/A",
                Environment.CurrentManagedThreadId,
                context.Response.StatusCode
            );
        }
    }
);

app.UseMiddleware<ComponentProxyMiddleware>();

app.MapGet(
    "/",
    (HttpContext context, ILogger<Program> logger) =>
    {
        var clientName = context.Items["ClientName"]?.ToString() ?? "Unknown-Client";

        var clientId = context.Items["ClientId"]?.ToString() ?? "Unknown";

        logger.LogInformation("[{ClientName}] Открыта главная страница.", clientName);

        return Results.Ok(
            new
            {
                message = "WOOOHOOO!!!",
                client = clientName,
                clientId,
            }
        );
    }
);

app.MapGet(
    "/api/config",
    (IConfiguration configuration) =>
        Results.Ok(
            new
            {
                appName = configuration["HOTEL_APP_NAME"] ?? "Hotel Booking Server",
                databasePath = configuration["HOTEL_DATABASE_PATH"] ?? "hotel.db",
                podName = Environment.MachineName,
            }
        )
);

app.MapGet(
    "/api/rooms",
    (BookingService service, HttpContext context, ILogger<Program> logger) =>
    {
        var clientName = context.Items["ClientName"]?.ToString() ?? "Unknown-Client";

        logger.LogInformation("[{ClientName}] Запрос списка комнат.", clientName);

        return Results.Ok(service.Data.Rooms);
    }
);

app.MapPost(
    "/api/rooms",
    async (
        BookingService service,
        IEventPublisher publisher,
        HttpContext context,
        ILogger<Program> logger,
        CreateRoomRequest request
    ) =>
    {
        var clientName = context.Items["ClientName"]?.ToString() ?? "Unknown-Client";

        logger.LogInformation(
            "[{ClientName}] Попытка создания номера: {RoomNumber}, HotelId: {HotelId}, Price: {PricePerNight}",
            clientName,
            request.RoomNumber,
            request.HotelId,
            request.PricePerNight
        );

        if (string.IsNullOrWhiteSpace(request.RoomNumber))
        {
            logger.LogWarning("[{ClientName}] Номер комнаты не указан.", clientName);
            return Results.BadRequest(new { message = "Номер комнаты обязателен." });
        }

        if (request.PricePerNight <= 0)
        {
            logger.LogWarning("[{ClientName}] Некорректная цена: {PricePerNight}", clientName, request.PricePerNight);
            return Results.BadRequest(new { message = "Цена за ночь должна быть больше нуля." });
        }

        var roomId = service.AddRoom(request.HotelId, request.RoomNumber, request.PricePerNight);

        await publisher.PublishAsync(RoomCreatedEvent.ToDomainEvent(roomId, request.HotelId, request.RoomNumber, request.PricePerNight, 0), context.RequestAborted);

        logger.LogInformation("[{ClientName}] Номер создан: {RoomId}", clientName, roomId);

        return Results.Created($"/api/rooms/{roomId}", new { id = roomId, hotelId = request.HotelId, roomNumber = request.RoomNumber, pricePerNight = request.PricePerNight });
    }
);

app.MapGet(
    "/api/guests",
    (BookingService service, HttpContext context, ILogger<Program> logger) =>
    {
        var clientName = context.Items["ClientName"]?.ToString() ?? "Unknown-Client";

        logger.LogInformation("[{ClientName}] Запрос списка гостей.", clientName);

        return Results.Ok(service.Data.Guests);
    }
);

app.MapGet(
    "/api/bookings",
    (BookingService service, HttpContext context, ILogger<Program> logger) =>
    {
        var clientName = context.Items["ClientName"]?.ToString() ?? "Unknown-Client";

        logger.LogInformation("[{ClientName}] Запрос списка бронирований.", clientName);

        return Results.Ok(service.Data.Bookings);
    }
);

app.MapGet(
    "/api/payments",
    (BookingService service, HttpContext context, ILogger<Program> logger) =>
    {
        var clientName = context.Items["ClientName"]?.ToString() ?? "Unknown-Client";

        logger.LogInformation("[{ClientName}] Запрос списка платежей.", clientName);

        return Results.Ok(service.Data.Payments);
    }
);

app.MapGet(
    "/api/check-availability",
    (
        BookingService service,
        HttpContext context,
        ILogger<Program> logger,
        Guid roomId,
        DateTime checkIn,
        DateTime checkOut
    ) =>
    {
        var clientName = context.Items["ClientName"]?.ToString() ?? "Unknown-Client";

        logger.LogInformation(
            "[{ClientName}] Проверка доступности номера {RoomId} с {CheckIn} по {CheckOut}",
            clientName,
            roomId,
            checkIn,
            checkOut
        );

        var roomExists = service.Data.Rooms.Any(room => room.Id == roomId);

        if (!roomExists)
        {
            logger.LogWarning("[{ClientName}] Номер {RoomId} не найден.", clientName, roomId);

            return Results.BadRequest(
                new { message = $"Номер с GUID '{roomId}' не найден в базе данных." }
            );
        }

        var isAvailable = service.CheckAvailability(roomId, checkIn, checkOut);

        logger.LogInformation(
            "[{ClientName}] Результат проверки номера {RoomId}: доступен = {IsAvailable}",
            clientName,
            roomId,
            isAvailable
        );

        return Results.Ok(new { roomId, isAvailable });
    }
);

app.MapPost(
    "/api/guests",
    async (
        BookingService service,
        IEventPublisher publisher,
        HttpContext context,
        ILogger<Program> logger,
        CreateGuestRequest request
    ) =>
    {
        var clientName = context.Items["ClientName"]?.ToString() ?? "Unknown-Client";

        logger.LogInformation(
            "[{ClientName}] Попытка создания гостя: {FullName}",
            clientName,
            request.FullName
        );

        if (string.IsNullOrWhiteSpace(request.FullName))
        {
            logger.LogWarning("[{ClientName}] Имя гостя пустое.", clientName);

            return Results.BadRequest(new { message = "ФИО гостя не может быть пустым." });
        }

        try
        {
            // Новый BookingService записывает гостя непосредственно в SQLite.
            var guest = service.AddGuest(request.FullName.Trim(), request.Email?.Trim() ?? "");
            var clientId = context.Items["ClientId"] is int currentClientId ? currentClientId : 0;
            var publishResult = await publisher.PublishAsync(
                DomainEvent.Create(
                    DomainEventTypes.GuestCreated,
                    guest.Id,
                    clientId,
                    new { guest.FullName, guest.Email }
                )
            );
            context.Response.Headers["X-Event-Ids"] = publishResult.EventId.ToString();

            logger.LogInformation(
                "[{ClientName}] Создан гость {GuestId} ({FullName})",
                clientName,
                guest.Id,
                guest.FullName
            );

            return Results.Created($"/api/guests/{guest.Id}", guest);
        }
        catch (Exception ex)
        {
            logger.LogError(ex, "[{ClientName}] Ошибка при создании гостя.", clientName);

            return Results.BadRequest(new { message = ex.Message });
        }
    }
);

app.MapPost(
    "/api/bookings",
    async (
        BookingService service,
        IEventPublisher publisher,
        HttpContext context,
        ILogger<Program> logger,
        CreateBookingRequest request
    ) =>
    {
        var clientName = context.Items["ClientName"]?.ToString() ?? "Unknown-Client";

        logger.LogInformation(
            "[{ClientName}] Создание бронирования. GuestId: {GuestId}, RoomId: {RoomId}",
            clientName,
            request.GuestId,
            request.RoomId
        );

        try
        {
            var room = service.Data.Rooms.FirstOrDefault(r => r.Id == request.RoomId);

            if (room is null)
            {
                logger.LogWarning(
                    "[{ClientName}] Номер {RoomId} не найден.",
                    clientName,
                    request.RoomId
                );

                return Results.BadRequest(
                    new { message = $"Номер с GUID '{request.RoomId}' отсутствует в базе данных." }
                );
            }

            var result = service.CreateBooking(
                request.GuestId,
                room.Id,
                request.CheckInDate,
                request.CheckOutDate,
                room.PricePerNight,
                clientName
            );

            var clientId = context.Items["ClientId"] is int currentClientId ? currentClientId : 0;
            var bookingPublication = await publisher.PublishAsync(
                DomainEvent.Create(
                    DomainEventTypes.BookingCreated,
                    result.booking.Id,
                    clientId,
                    result.createdEvent
                )
            );
            var reservationPublication = await publisher.PublishAsync(
                DomainEvent.Create(
                    DomainEventTypes.RoomReserved,
                    result.booking.RoomId,
                    clientId,
                    result.reservedEvent
                )
            );
            context.Response.Headers["X-Event-Ids"] =
                $"{bookingPublication.EventId},{reservationPublication.EventId}";

            logger.LogInformation(
                "[{ClientName}] Бронирование {BookingId} успешно создано.",
                clientName,
                result.booking.Id
            );

            return Results.Created(
                $"/api/bookings/{result.booking.Id}",
                new
                {
                    Booking = result.booking,
                    CreatedEvent = result.createdEvent,
                    ReservedEvent = result.reservedEvent,
                }
            );
        }
        catch (Exception ex)
        {
            logger.LogError(ex, "[{ClientName}] Ошибка при создании бронирования.", clientName);

            return Results.BadRequest(new { message = ex.Message });
        }
    }
);

app.MapPost(
    "/api/bookings/{id:guid}/pay",
    async (
        BookingService service,
        IEventPublisher publisher,
        HttpContext context,
        ILogger<Program> logger,
        Guid id,
        PayBookingRequest request
    ) =>
    {
        var clientName = context.Items["ClientName"]?.ToString() ?? "Unknown-Client";

        logger.LogInformation(
            "[{ClientName}] Оплата бронирования {BookingId} на сумму {Amount}",
            clientName,
            id,
            request.Amount
        );

        try
        {
            var result = service.PayBooking(id, request.Amount);
            var clientId = context.Items["ClientId"] is int currentClientId ? currentClientId : 0;
            var publishResult = await publisher.PublishAsync(
                DomainEvent.Create(
                    DomainEventTypes.PaymentCompleted,
                    result.payment.Id,
                    clientId,
                    result.paymentEvent
                )
            );
            context.Response.Headers["X-Event-Ids"] = publishResult.EventId.ToString();

            logger.LogInformation(
                "[{ClientName}] Оплата бронирования {BookingId} прошла успешно.",
                clientName,
                id
            );

            return Results.Ok(
                new
                {
                    Payment = result.payment,
                    PaymentEvent = result.paymentEvent,
                    Change = result.change > 0 ? result.change : (decimal?)null,
                }
            );
        }
        catch (Exception ex)
        {
            logger.LogError(
                ex,
                "[{ClientName}] Ошибка при оплате бронирования {BookingId}.",
                clientName,
                id
            );

            return Results.BadRequest(new { message = ex.Message });
        }
    }
);

app.MapPost(
    "/api/bookings/{id:guid}/cancel",
    async (
        BookingService service,
        IEventPublisher publisher,
        HttpContext context,
        ILogger<Program> logger,
        Guid id,
        CancelBookingRequest request
    ) =>
    {
        var clientName = context.Items["ClientName"]?.ToString() ?? "Unknown-Client";

        logger.LogInformation(
            "[{ClientName}] Отмена бронирования {BookingId}. Причина: {Reason}",
            clientName,
            id,
            request.Reason
        );

        try
        {
            var cancelEvent = service.CancelBooking(id, request.Reason);
            var clientId = context.Items["ClientId"] is int currentClientId ? currentClientId : 0;
            var publishResult = await publisher.PublishAsync(
                DomainEvent.Create(
                    DomainEventTypes.BookingCancelled,
                    cancelEvent.BookingId,
                    clientId,
                    cancelEvent
                )
            );
            context.Response.Headers["X-Event-Ids"] = publishResult.EventId.ToString();

            logger.LogInformation(
                "[{ClientName}] Бронирование {BookingId} отменено.",
                clientName,
                id
            );

            return Results.Ok(new { CancelledEvent = cancelEvent });
        }
        catch (Exception ex)
        {
            logger.LogError(
                ex,
                "[{ClientName}] Ошибка при отмене бронирования {BookingId}.",
                clientName,
                id
            );

            return Results.BadRequest(new { message = ex.Message });
        }
    }
);

app.MapFallback(
    (HttpContext context) =>
    {
        var logger = context.RequestServices.GetRequiredService<ILogger<Program>>();

        var clientName = context.Items["ClientName"]?.ToString() ?? "Unknown-Client";

        logger.LogWarning(
            "[{ClientName}] Несуществующий маршрут: {Path}",
            clientName,
            context.Request.Path
        );

        return Results.NotFound(new { message = "LoL, WRONG URL" });
    }
);

app.Run();

public record AvailabilityRequest(bool Available);

public record CreateGuestRequest(string FullName, string? Email = "");

public record CreateRoomRequest(Guid HotelId, string RoomNumber, decimal PricePerNight);
