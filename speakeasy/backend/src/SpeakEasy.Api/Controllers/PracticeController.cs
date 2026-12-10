using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Caching.Distributed;
using SpeakEasy.Api.Ai;
using SpeakEasy.Api.Contracts;
using SpeakEasy.Api.Data;
using SpeakEasy.Api.Services;

namespace SpeakEasy.Api.Controllers;

[ApiController]
[Route("api")]
[EnableRateLimiting("ai")]
public class PracticeController(IAiTutor ai, IDistributedCache cache, AppDbContext db, ILogger<PracticeController> log) : ControllerBase
{
    /// <summary>
    /// Speaking-practice answer check. Exact / near-exact answers are decided by
    /// rules; everything else goes to the AI, which accepts any grammatically
    /// valid paraphrase. Identical questions are cached (Redis when configured).
    /// </summary>
    [HttpPost("practice/evaluate")]
    public async Task<ActionResult<EvaluateResponse>> Evaluate(EvaluateRequest req, CancellationToken ct)
    {
        var rules = AnswerEvaluator.Evaluate(req.UserAnswer, req.AcceptedAnswers, req.ExpectedTense);
        if (rules.Verdict == Verdict.Correct) return FromRules(rules);

        var key = "eval:" + Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(
            $"{req.TeluguSentence}|{string.Join('|', req.AcceptedAnswers)}|{AnswerEvaluator.Normalize(req.UserAnswer)}")))[..32];
        if (await cache.GetStringAsync(key, ct) is { } hit)
            return JsonSerializer.Deserialize<EvaluateResponse>(hit)!;

        try
        {
            var r = await ai.EvaluateAnswerAsync(req.TeluguSentence, req.AcceptedAnswers, req.UserAnswer, ct);
            var response = new EvaluateResponse(
                r.IsCorrect, r.IsCorrect && r.IsPerfect, r.Score, r.CorrectSentence,
                string.IsNullOrWhiteSpace(r.NaturalAlternative) ? null : r.NaturalAlternative,
                r.ExplanationTe, r.Issues.Select(i => new IssueDto(i.Title, i.ExplanationTe)).ToList(), "ai");
            await cache.SetStringAsync(key, JsonSerializer.Serialize(response),
                new DistributedCacheEntryOptions { AbsoluteExpirationRelativeToNow = TimeSpan.FromDays(7) }, ct);
            return response;
        }
        catch (AiUnavailableException e)
        {
            log.LogInformation("AI evaluation unavailable, using rules: {Message}", e.Message);
            return FromRules(rules);
        }
    }

    private static EvaluateResponse FromRules(EvaluationResult r) => new(
        r.Verdict != Verdict.Incorrect,
        r.Verdict == Verdict.Correct,
        r.Score,
        r.CorrectSentence,
        null,
        r.Verdict switch
        {
            Verdict.Correct => "అద్భుతం! మీ వాక్యం పూర్తిగా సరైనది.",
            Verdict.Acceptable => "బాగుంది! మీ వాక్యం సరైనదే, చిన్న తేడాలు మాత్రమే ఉన్నాయి.",
            _ when r.Issues.Count > 0 => string.Join("\n", r.Issues.Select(i => i.ExplanationTe)),
            _ => "వాక్యంలో కొన్ని పదాలు తేడాగా ఉన్నాయి. సరైన వాక్యాన్ని విని మళ్ళీ ప్రయత్నించండి.",
        },
        r.Issues.Select(i => new IssueDto(i.Title, i.ExplanationTe)).ToList(),
        "rules");

    /// <summary>
    /// One turn of AI role-play. The client sends the conversation so far
    /// (stateless server; history is trimmed server-side).
    /// </summary>
    [HttpPost("conversation/reply")]
    public async Task<ActionResult<ConversationResponse>> Reply(ConversationRequest req, CancellationToken ct)
    {
        var doc = await db.ContentDocuments.AsNoTracking().FirstOrDefaultAsync(d => d.Id == "scenario:" + req.ScenarioId, ct);
        if (doc is null) return NotFound(new { error = "Unknown scenario." });
        var s = JsonDocument.Parse(doc.Json).RootElement;
        var scenario = new ScenarioInfo(
            req.ScenarioId, s.GetProperty("title").GetString()!, s.GetProperty("aiRole").GetString()!,
            s.GetProperty("goal").GetString()!, s.GetProperty("opening").GetString()!);

        if (req.Messages.Count == 0 || req.Messages[^1].Role != "user")
            return BadRequest(new { error = "The last message must be from the user." });

        try
        {
            var r = await ai.ReplyAsync(scenario, req.Level, req.Messages.Select(m => new ChatTurn(m.Role, m.Content)).ToList(), ct);
            return new ConversationResponse(r.Reply,
                new FeedbackDto(r.Feedback.HasMistake, r.Feedback.Corrected, r.Feedback.ExplanationTe, r.Feedback.NaturalAlternative),
                r.SuggestedLevel);
        }
        catch (AiUnavailableException e)
        {
            return Problem(title: e.Message, statusCode: StatusCodes.Status503ServiceUnavailable);
        }
    }
}
