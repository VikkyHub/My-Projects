using FirebaseAdmin;
using FirebaseAdmin.Messaging;
using Google.Apis.Auth.OAuth2;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using SpeakEasy.Api.Data;
using SpeakEasy.Api.Options;

namespace SpeakEasy.Api.Services;

/// <summary>
/// Sends the daily practice reminder through Firebase Cloud Messaging.
/// Everyone subscribed to the "daily-reminder" topic gets a generic nudge;
/// signed-in users whose streak is at risk get a personal message.
/// Disabled when no Firebase credentials are configured.
/// </summary>
public class DailyReminderService(IServiceScopeFactory scopes, IOptions<NotificationOptions> options, ILogger<DailyReminderService> log)
    : BackgroundService
{
    private static readonly TimeZoneInfo Ist = TimeZoneInfo.FindSystemTimeZoneById("Asia/Kolkata");

    protected override async Task ExecuteAsync(CancellationToken stop)
    {
        var o = options.Value;
        if (string.IsNullOrWhiteSpace(o.FirebaseCredentialsPath) || !File.Exists(o.FirebaseCredentialsPath))
        {
            log.LogInformation("Push notifications disabled (no Firebase credentials).");
            return;
        }
        FirebaseApp.Create(new AppOptions
        {
            Credential = CredentialFactory.FromFile<ServiceAccountCredential>(o.FirebaseCredentialsPath).ToGoogleCredential(),
        });
        var at = TimeOnly.Parse(o.DailyReminderTimeIst);

        while (!stop.IsCancellationRequested)
        {
            var nowIst = TimeZoneInfo.ConvertTime(DateTimeOffset.UtcNow, Ist);
            var next = nowIst.Date.Add(at.ToTimeSpan());
            if (next <= nowIst.DateTime) next = next.AddDays(1);
            await Task.Delay(next - nowIst.DateTime, stop);
            try
            {
                await SendAsync(DateOnly.FromDateTime(next), stop);
            }
            catch (Exception e) when (e is not OperationCanceledException)
            {
                log.LogError(e, "Daily reminder failed");
            }
        }
    }

    private async Task SendAsync(DateOnly today, CancellationToken ct)
    {
        var fcm = FirebaseMessaging.DefaultInstance;
        await fcm.SendAsync(new Message
        {
            Topic = "daily-reminder",
            Notification = new Notification
            {
                Title = "ఈ రోజు ఇంగ్లీష్ సాధన చేశారా? 🗣️",
                Body = "Just 10 minutes of speaking practice keeps you improving!",
            },
        }, ct);

        // Personal streak-saver for learners who practised yesterday but not today.
        using var scope = scopes.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var yesterday = today.AddDays(-1);
        var tokens = await db.Progress
            .Where(p => p.LastActiveDay == yesterday && p.CurrentStreak >= 2)
            .Join(db.DeviceTokens, p => p.UserId, d => d.UserId, (p, d) => new { d.Token, p.CurrentStreak })
            .ToListAsync(ct);
        foreach (var batch in tokens.Chunk(500))
        {
            await fcm.SendEachAsync(batch.Select(t => new Message
            {
                Fid = t.Token, // the app registers with FCM register()/onRegistered (FID-based)
                Notification = new Notification
                {
                    Title = $"🔥 {t.CurrentStreak}-day streak in danger!",
                    Body = "మీ streak కాపాడుకోండి — ఒక చిన్న పాఠం చాలు.",
                },
            }).ToList(), ct);
        }
        log.LogInformation("Daily reminders sent ({Count} streak alerts)", tokens.Count);
    }
}
