using System;
using System.Collections.Generic;
using System.IO;
using HotelBooking;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.FileProviders;
using Microsoft.Extensions.Logging.Abstractions;
using Xunit;

namespace Server.Tests;

public class TestHostEnvironment : IWebHostEnvironment
{
    public string EnvironmentName { get; set; } = "Test";
    public string ApplicationName { get; set; } = "Server.Tests";
    public string WebRootPath { get; set; } = string.Empty;
    public IFileProvider WebRootFileProvider { get; set; } = new NullFileProvider();
    public string ContentRootPath { get; set; }
    public IFileProvider ContentRootFileProvider { get; set; } = new NullFileProvider();
}

public class BookingServiceTests : IDisposable
{
    private readonly string _root;
    private readonly BookingService _service;

    public BookingServiceTests()
    {
        _root = Path.Combine(Path.GetTempPath(), $"hotel-test-{Guid.NewGuid():N}");
        Directory.CreateDirectory(_root);

        var primary = Path.Combine(_root, "hotel_primary.db");
        var replica = Path.Combine(_root, "hotel_replica.db");

        var config = new ConfigurationBuilder()
            .AddInMemoryCollection(
                new[]
                {
                    new KeyValuePair<string, string>(
                        "ConnectionStrings:HotelPrimaryDb",
                        $"Data Source={primary}"
                    ),
                    new KeyValuePair<string, string>(
                        "ConnectionStrings:HotelReplicaDb",
                        $"Data Source={replica}"
                    ),
                }
            )
            .Build();

        _service = new BookingService(
            NullLogger<BookingService>.Instance,
            config,
            new TestHostEnvironment { ContentRootPath = _root }
        );
    }

    public void Dispose()
    {
        try
        {
            Directory.Delete(_root, true);
        }
        catch { }
    }

    [Fact]
    public void GetDatabaseStatus_ReturnsPrimaryActive()
    {
        var status = _service.GetDatabaseStatus();
        Assert.Equal(BookingService.DatabaseAvailability.AVAILABLE, status.Primary);
        Assert.Equal(BookingService.DatabaseAvailability.AVAILABLE, status.Replica);
        Assert.Equal("Primary", status.ActiveDatabase);
    }

    [Fact]
    public void AddGuest_StoresGuest()
    {
        var guest = _service.AddGuest("Ivan Ivanov", "ivan@example.com");
        Assert.NotEqual(Guid.Empty, guest.Id);
        Assert.Equal("Ivan Ivanov", guest.FullName);

        var data = _service.Data;
        Assert.Contains(data.Guests, g => g.Id == guest.Id);
    }

    [Fact]
    public void CheckAvailability_UnknownRoom_ReturnsTrue()
    {
        var result = _service.CheckAvailability(
            Guid.NewGuid(),
            DateTime.Today.AddDays(1),
            DateTime.Today.AddDays(2)
        );
        Assert.True(result);
    }

    [Fact]
    public void CreateBooking_InvalidDates_ThrowsArgumentException()
    {
        var ex = Assert.Throws<ArgumentException>(() =>
            _service.CreateBooking(
                Guid.NewGuid(),
                Guid.NewGuid(),
                DateTime.Today.AddDays(2),
                DateTime.Today.AddDays(1),
                100m,
                "client"
            )
        );
        Assert.Contains("Дата выезда", ex.Message);
    }

    [Fact]
    public void SetPrimaryAvailable_TogglesActiveDatabase()
    {
        _service.SetPrimaryAvailable(false);
        var status = _service.GetDatabaseStatus();
        Assert.Equal(BookingService.DatabaseAvailability.UNAVAILABLE, status.Primary);
        Assert.Equal("Replica", status.ActiveDatabase);

        _service.SetPrimaryAvailable(true);
        status = _service.GetDatabaseStatus();
        Assert.Equal(BookingService.DatabaseAvailability.AVAILABLE, status.Primary);
        Assert.Equal("WRONG!!", status.ActiveDatabase);
    }
}
