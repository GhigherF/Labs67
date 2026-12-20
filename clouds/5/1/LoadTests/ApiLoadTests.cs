using System.Net.Http;
using System.Text;
using System.Text.Json;
using Xunit;

namespace LoadTests;

public sealed class ApiLoadTests
{
    private const string BaseUrl = "http://localhost:8080";
    private static readonly HttpClient HttpClient = new() { Timeout = TimeSpan.FromSeconds(60) };

    [Fact]
    public async Task LoadTest_BookingFlow_ConcurrentRequests()
    {
        const int concurrentUsers = 20;
        const int requestsPerUser = 5;
        var results = new System.Collections.Concurrent.ConcurrentBag<LoadResult>();

        int totalRequests = concurrentUsers * requestsPerUser;

        var allDates = new List<(DateTime CheckIn, DateTime CheckOut)>();
        var baseDate = DateTime.UtcNow.Date.AddDays(30);
        var runId = Guid.NewGuid().ToString("N")[..8];

        for (int req = 0; req < totalRequests; req++)
        {
            var checkIn = baseDate.AddDays(req * 3);
            var checkOut = checkIn.AddDays(2);
            allDates.Add((checkIn, checkOut));
        }

        var tasks = Enumerable
            .Range(0, concurrentUsers)
            .Select(async userId =>
            {
                for (int i = 0; i < requestsPerUser; i++)
                {
                    var slotIndex = userId * requestsPerUser + i;
                    var (checkIn, checkOut) = allDates[slotIndex];

                    var sw = System.Diagnostics.Stopwatch.StartNew();
                    try
                    {
                        var hotelId = Guid.Parse("11111111-1111-1111-1111-111111111111");
                        var roomPayload = JsonSerializer.Serialize(
                            new
                            {
                                HotelId = hotelId,
                                RoomNumber = $"LOAD-TEST-{runId}-{slotIndex}",
                                PricePerNight = 100.0m,
                            }
                        );
                        var roomResp = await HttpClient.PostAsync(
                            $"{BaseUrl}/api/rooms",
                            new StringContent(roomPayload, Encoding.UTF8, "application/json")
                        );
                        roomResp.EnsureSuccessStatusCode();
                        var roomJson = await roomResp.Content.ReadAsStringAsync();
                        var room = JsonSerializer.Deserialize<RoomCreateResponse>(
                            roomJson,
                            JsonOpts
                        );
                        var roomId = room!.Id;

                        var guestPayload = JsonSerializer.Serialize(
                            new
                            {
                                FullName = $"LT User{userId}-{i}",
                                Email = $"lt{userId}-{i}@test.com",
                            }
                        );
                        var guestResp = await HttpClient.PostAsync(
                            $"{BaseUrl}/api/guests",
                            new StringContent(guestPayload, Encoding.UTF8, "application/json")
                        );
                        guestResp.EnsureSuccessStatusCode();
                        var guestJson = await guestResp.Content.ReadAsStringAsync();
                        var guest = JsonSerializer.Deserialize<Guest>(guestJson, JsonOpts);

                        var bookingPayload = JsonSerializer.Serialize(
                            new
                            {
                                GuestId = guest!.Id,
                                RoomId = roomId,
                                CheckInDate = checkIn.ToString("yyyy-MM-ddTHH:mm:ss"),
                                CheckOutDate = checkOut.ToString("yyyy-MM-ddTHH:mm:ss"),
                            }
                        );
                        var bookingResp = await HttpClient.PostAsync(
                            $"{BaseUrl}/api/bookings",
                            new StringContent(bookingPayload, Encoding.UTF8, "application/json")
                        );
                        bookingResp.EnsureSuccessStatusCode();

                        sw.Stop();
                        results.Add(
                            new LoadResult { Success = true, ElapsedMs = sw.ElapsedMilliseconds }
                        );
                    }
                    catch (Exception ex)
                    {
                        sw.Stop();
                        string errorMsg = ex.Message;
                        if (ex is HttpRequestException hre && hre.Data.Contains("ResponseBody"))
                        {
                            errorMsg += $" | Body: {hre.Data["ResponseBody"]}";
                        }
                        results.Add(
                            new LoadResult
                            {
                                Success = false,
                                ElapsedMs = sw.ElapsedMilliseconds,
                                Error = errorMsg,
                            }
                        );
                    }
                }
            });

        await Task.WhenAll(tasks);

        var all = results.ToList();
        var success = all.Count(r => r.Success);
        var failed = all.Count(r => !r.Success);
        var total = all.Count;

        var errorGroups = all.Where(r => !r.Success)
            .GroupBy(r => r.Error)
            .OrderByDescending(g => g.Count());
        foreach (var g in errorGroups.Take(5))
        {
            Console.WriteLine($"  Error ({g.Count()}x): {g.Key}");
        }

        if (success > 0)
        {
            var avgMs = all.Where(r => r.Success).Average(r => r.ElapsedMs);
            var p95Ms = Percentile(
                all.Where(r => r.Success).Select(r => r.ElapsedMs).OrderBy(x => x).ToList(),
                95
            );
            var throughput = total / (all.Max(r => r.ElapsedMs) / 1000.0);

            Console.WriteLine("=== LOAD TEST ===");
            Console.WriteLine($"Total requests: {total}");
            Console.WriteLine($"Successful: {success}");
            Console.WriteLine($"Errors: {failed}");
            Console.WriteLine($"Success rate: {success * 100.0 / total:F1}%");
            Console.WriteLine($"Avg latency: {avgMs:F0}ms");
            Console.WriteLine($"P95 latency: {p95Ms:F0}ms");
            Console.WriteLine($"Throughput: {throughput:F1} req/s");
        }
        else
        {
            Console.WriteLine("=== LOAD TEST ===");
            Console.WriteLine($"Total requests: {total}");
            Console.WriteLine($"Successful: 0");
            Console.WriteLine($"Errors: {failed}");
        }

        Assert.True(success > 0, "At least one request should pass");
        Assert.True(
            success * 1.0 / total > 0.3,
            "Success rate should be > 30% (artificial errors in code)"
        );
    }

    private static double Percentile(List<long> sorted, int p)
    {
        if (sorted.Count == 0)
            return 0;
        var idx = (int)Math.Ceiling(p / 100.0 * sorted.Count) - 1;
        return sorted[Math.Max(0, idx)];
    }

    private static readonly JsonSerializerOptions JsonOpts = new()
    {
        PropertyNameCaseInsensitive = true,
    };

    private sealed class LoadResult
    {
        public bool Success { get; init; }
        public long ElapsedMs { get; init; }
        public string? Error { get; init; }
    }

    private sealed class Room
    {
        public Guid Id { get; set; }
        public Guid HotelId { get; set; }
        public string RoomNumber { get; set; } = "";
        public decimal PricePerNight { get; set; }
    }

    private sealed class RoomCreateResponse
    {
        public Guid Id { get; set; }
        public Guid HotelId { get; set; }
        public string RoomNumber { get; set; } = "";
        public decimal PricePerNight { get; set; }
    }

    private sealed class Guest
    {
        public Guid Id { get; set; }
        public string FullName { get; set; } = "";
        public string Email { get; set; } = "";
    }
}
