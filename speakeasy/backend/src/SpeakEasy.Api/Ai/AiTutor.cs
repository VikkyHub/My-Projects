using System.Text.Json;
using System.Text.Json.Serialization;

namespace SpeakEasy.Api.Ai;

public record ChatTurn(string Role, string Content);

public record ScenarioInfo(string Id, string Title, string AiRole, string Goal, string Opening);

public record AiIssue(string Title, string ExplanationTe);

public record AiEvaluation(
    bool IsCorrect,
    bool IsPerfect,
    int Score,
    string CorrectSentence,
    string NaturalAlternative,
    string ExplanationTe,
    IReadOnlyList<AiIssue> Issues);

public record TurnFeedback(bool HasMistake, string? Corrected, string? ExplanationTe, string? NaturalAlternative);

public record ConversationTurnResult(string Reply, TurnFeedback Feedback, string SuggestedLevel);

/// <summary>AI tutor abstraction, so the provider can be swapped or faked in tests.</summary>
public interface IAiTutor
{
    Task<AiEvaluation> EvaluateAnswerAsync(string teluguSentence, IReadOnlyList<string> acceptedAnswers, string userAnswer, CancellationToken ct);

    Task<ConversationTurnResult> ReplyAsync(ScenarioInfo scenario, string level, IReadOnlyList<ChatTurn> history, CancellationToken ct);
}

/// <summary>Thrown when the AI cannot answer (not configured, refused, malformed output, outage).</summary>
public class AiUnavailableException(string message, Exception? inner = null) : Exception(message, inner);

public static class Levels
{
    public static readonly string[] All = ["beginner", "intermediate", "advanced"];

    public static string Normalize(string? level) => All.Contains(level) ? level! : "beginner";

    /// <summary>Difficulty changes at most one step per turn.</summary>
    public static string Clamp(string current, string? suggested)
    {
        var c = Array.IndexOf(All, Normalize(current));
        var s = Array.IndexOf(All, Normalize(suggested ?? current));
        return All[Math.Clamp(s, c - 1, c + 1)];
    }
}

internal static class AiJson
{
    public static readonly JsonSerializerOptions Options = new()
    {
        PropertyNameCaseInsensitive = true,
        DefaultIgnoreCondition = JsonIgnoreCondition.WhenWritingNull,
    };
}
