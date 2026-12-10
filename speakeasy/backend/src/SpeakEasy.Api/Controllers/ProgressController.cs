using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SpeakEasy.Api.Contracts;
using SpeakEasy.Api.Data;
using SpeakEasy.Api.Domain;
using SpeakEasy.Api.Services;

namespace SpeakEasy.Api.Controllers;

[ApiController]
[Authorize]
[Route("api/progress")]
public class ProgressController(AppDbContext db) : ControllerBase
{
    [HttpGet]
    public async Task<ActionResult<ProgressDto>> Get(CancellationToken ct) => ToDto(await Load(ct));

    /// <summary>
    /// Offline-first sync: the device uploads its progress, the server merges
    /// (union of learned items, max of counters) and returns the result.
    /// </summary>
    [HttpPost("sync")]
    public async Task<ActionResult<ProgressDto>> Sync(ProgressDto local, CancellationToken ct)
    {
        var p = await Load(ct);
        p.Xp = Math.Max(p.Xp, local.Xp);
        p.BestStreak = Math.Max(Math.Max(p.BestStreak, local.BestStreak), local.CurrentStreak);
        var localDay = DateOnly.TryParse(local.LastActiveDay, out var d) ? d : (DateOnly?)null;
        if (localDay is not null && (p.LastActiveDay is null || localDay >= p.LastActiveDay))
        {
            p.LastActiveDay = localDay;
            p.CurrentStreak = local.CurrentStreak;
        }
        p.WordsLearned = p.WordsLearned.Union(local.WordsLearned).Take(20_000).ToList();
        p.LessonsCompleted = p.LessonsCompleted.Union(local.LessonsCompleted).Take(5_000).ToList();
        p.SpeakingSeconds = Math.Max(p.SpeakingSeconds, local.SpeakingSeconds);
        p.DailyGoalMinutes = Math.Clamp(local.DailyGoalMinutes, 1, 240);
        p.QuizzesTaken = Math.Max(p.QuizzesTaken, local.QuizzesTaken);
        p.QuizCorrect = Math.Max(p.QuizCorrect, local.QuizCorrect);
        p.QuizTotal = Math.Max(p.QuizTotal, local.QuizTotal);
        p.SpeakingAttempts = Math.Max(p.SpeakingAttempts, local.SpeakingAttempts);
        p.SpeakingCorrect = Math.Max(p.SpeakingCorrect, local.SpeakingCorrect);
        p.UpdatedAt = DateTime.UtcNow;
        await db.SaveChangesAsync(ct);
        return ToDto(p);
    }

    private async Task<UserProgress> Load(CancellationToken ct)
    {
        var id = User.UserId();
        var p = await db.Progress.FindAsync([id], ct);
        if (p is null)
        {
            p = new UserProgress { UserId = id };
            db.Progress.Add(p);
        }
        return p;
    }

    private static ProgressDto ToDto(UserProgress p) => new(
        p.Xp, p.CurrentStreak, p.BestStreak, p.LastActiveDay?.ToString("yyyy-MM-dd"), p.WordsLearned, p.LessonsCompleted,
        p.SpeakingSeconds, p.DailyGoalMinutes, p.QuizzesTaken, p.QuizCorrect, p.QuizTotal, p.SpeakingAttempts, p.SpeakingCorrect);
}
