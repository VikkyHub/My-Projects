using System.Text.Json;
using Anthropic;
using Anthropic.Exceptions;
using Anthropic.Models.Beta.Messages;
using Microsoft.Extensions.Options;
using SpeakEasy.Api.Options;

namespace SpeakEasy.Api.Ai;

/// <summary>
/// Claude-backed tutor. Uses structured outputs (JSON schema) so every reply
/// parses, and server-side refusal fallbacks so a safety-classifier decline is
/// re-served by a fallback model inside the same call.
/// </summary>
public class ClaudeAiTutor(AnthropicClient client, IOptions<AiOptions> options, ILogger<ClaudeAiTutor> log) : IAiTutor
{
    private readonly AiOptions _o = options.Value;

    // ---------------------------------------------------------------- evaluate

    private const string EvaluateSystem = """
        You are a kind, expert English teacher for Telugu speakers who are learning spoken English.
        The learner saw a Telugu sentence and spoke its English translation. Their words came from
        speech-to-text, so ignore capitalisation, punctuation and obvious recognition slips (e.g. "ate" vs "eight").

        Judge MEANING and GRAMMAR, never exact wording:
        - isCorrect = true if the answer is grammatically correct English that faithfully conveys the
          Telugu sentence, even if worded differently from the reference answers.
        - isPerfect = true only if it is also natural, idiomatic English.
        - score: 0-100 (meaning 50%, grammar 40%, naturalness 10%).
        - correctSentence: the learner's sentence minimally corrected; if it was already correct, repeat it cleaned up.
        - naturalAlternative: how a fluent speaker would usually say it (may equal correctSentence).
        - explanationTe: 1-3 short, encouraging sentences in simple Telugu (Telugu script) explaining the main mistake
          and the rule. Keep English grammar terms in English, e.g. "నిన్న జరిగిన పని కాబట్టి Past Simple Tense ఉపయోగించాలి."
          If the answer is correct, praise briefly in Telugu.
        - issues: one entry per distinct mistake (empty when correct). title in English (max 8 words), explanationTe in Telugu.
        """;

    private static readonly Dictionary<string, JsonElement> EvaluateSchema = Schema(new
    {
        type = "object",
        additionalProperties = false,
        required = new[] { "isCorrect", "isPerfect", "score", "correctSentence", "naturalAlternative", "explanationTe", "issues" },
        properties = new
        {
            isCorrect = new { type = "boolean" },
            isPerfect = new { type = "boolean" },
            score = new { type = "integer" },
            correctSentence = new { type = "string" },
            naturalAlternative = new { type = "string" },
            explanationTe = new { type = "string" },
            issues = new
            {
                type = "array",
                items = new
                {
                    type = "object",
                    additionalProperties = false,
                    required = new[] { "title", "explanationTe" },
                    properties = new { title = new { type = "string" }, explanationTe = new { type = "string" } },
                },
            },
        },
    });

    public async Task<AiEvaluation> EvaluateAnswerAsync(
        string teluguSentence, IReadOnlyList<string> acceptedAnswers, string userAnswer, CancellationToken ct)
    {
        var prompt = $"""
            Telugu sentence: {teluguSentence}
            Reference answers (any equivalent correct answer is also fine):
            {string.Join("\n", acceptedAnswers.Select(a => "- " + a))}
            Learner said: "{userAnswer}"
            """;
        var raw = await CompleteJsonAsync(EvaluateSystem, [new ChatTurn("user", prompt)], EvaluateSchema, ct);
        var r = JsonSerializer.Deserialize<AiEvaluation>(raw, AiJson.Options) ?? throw new AiUnavailableException("Empty evaluation");
        return r with { Score = Math.Clamp(r.Score, 0, 100) };
    }

    // ------------------------------------------------------------ conversation

    private static string LevelGuide(string level) => level switch
    {
        "advanced" => "ADVANCED: speak naturally at a fluent, professional level. Use idioms and phrasal verbs, ask open questions that need longer answers, and point out unnatural phrasing as well as errors.",
        "intermediate" => "INTERMEDIATE: use everyday English with common phrasal verbs, sentences up to ~15 words, and ask follow-up questions that need a full sentence.",
        _ => "BEGINNER: use very simple, short sentences (max ~10 words), common words only, one question at a time. Be extra patient and encouraging.",
    };

    private static string ConversationSystem(ScenarioInfo s, string level) => $"""
        You are an English conversation partner in a speaking-practice app for Telugu speakers.
        Role-play scenario: "{s.Title}". You are {s.AiRole}. The learner's goal: {s.Goal}
        You opened the conversation by saying: "{s.Opening}"

        Difficulty — {LevelGuide(level)}

        Every turn:
        1. reply: stay in character and keep the conversation moving towards the goal. 1-3 sentences, then usually a question.
           Never explain grammar inside the reply; corrections go in feedback only.
        2. feedback on the learner's LAST message only. Their text may come from speech-to-text, so ignore punctuation,
           capitalisation and likely recognition slips.
           - hasMistake: true only for real grammar / word-choice errors that a teacher would correct.
           - corrected: the learner's message, minimally corrected ("" if no mistake).
           - explanationTe: polite, 1-2 short sentences in simple Telugu (Telugu script) explaining the mistake; keep grammar
             terms in English. "" if no mistake.
           - naturalAlternative: a more natural way a native speaker would say it, or "" if theirs was already natural.
        3. suggestedLevel: "beginner", "intermediate" or "advanced". Suggest the next level up only when the learner's last
           few messages were correct and fluent for the current level; suggest one level down if they are clearly struggling
           or replying in Telugu; otherwise keep "{level}".
        If the learner writes in Telugu, reply in simple English and in explanationTe show them how to say it in English.
        Keep everything friendly, respectful and suitable for all ages.
        """;

    private static readonly Dictionary<string, JsonElement> ConversationSchema = Schema(new
    {
        type = "object",
        additionalProperties = false,
        required = new[] { "reply", "feedback", "suggestedLevel" },
        properties = new
        {
            reply = new { type = "string" },
            feedback = new
            {
                type = "object",
                additionalProperties = false,
                required = new[] { "hasMistake", "corrected", "explanationTe", "naturalAlternative" },
                properties = new
                {
                    hasMistake = new { type = "boolean" },
                    corrected = new { type = "string" },
                    explanationTe = new { type = "string" },
                    naturalAlternative = new { type = "string" },
                },
            },
            suggestedLevel = new { type = "string", @enum = Levels.All },
        },
    });

    public async Task<ConversationTurnResult> ReplyAsync(
        ScenarioInfo scenario, string level, IReadOnlyList<ChatTurn> history, CancellationToken ct)
    {
        level = Levels.Normalize(level);
        var raw = await CompleteJsonAsync(ConversationSystem(scenario, level), history, ConversationSchema, ct);
        var r = JsonSerializer.Deserialize<ConversationTurnResult>(raw, AiJson.Options)
                ?? throw new AiUnavailableException("Empty reply");
        static string? Blank(string? s) => string.IsNullOrWhiteSpace(s) ? null : s;
        return r with
        {
            Feedback = new TurnFeedback(r.Feedback.HasMistake, Blank(r.Feedback.Corrected), Blank(r.Feedback.ExplanationTe), Blank(r.Feedback.NaturalAlternative)),
            SuggestedLevel = Levels.Clamp(level, r.SuggestedLevel),
        };
    }

    // ------------------------------------------------------------------ shared

    /// <summary>
    /// Builds a valid alternating user/assistant message list that starts with
    /// a user turn, trimmed to the configured history length.
    /// </summary>
    internal static List<ChatTurn> PrepareHistory(IReadOnlyList<ChatTurn> history, int max)
    {
        var merged = new List<ChatTurn>();
        foreach (var t in history)
        {
            var role = t.Role == "assistant" ? "assistant" : "user";
            var text = t.Content.Trim();
            if (text.Length == 0) continue;
            if (text.Length > 1000) text = text[..1000];
            if (merged.Count > 0 && merged[^1].Role == role)
                merged[^1] = merged[^1] with { Content = merged[^1].Content + "\n" + text };
            else
                merged.Add(new ChatTurn(role, text));
        }
        if (merged.Count > max) merged = merged[^max..];
        while (merged.Count > 0 && merged[0].Role != "user") merged.RemoveAt(0);
        if (merged.Count == 0 || merged[^1].Role != "user")
            throw new ArgumentException("The conversation must end with a learner message.");
        return merged;
    }

    private async Task<string> CompleteJsonAsync(
        string system, IReadOnlyList<ChatTurn> history, Dictionary<string, JsonElement> schema, CancellationToken ct)
    {
        var messages = PrepareHistory(history, _o.MaxHistoryMessages)
            .Select(t => t.Role == "user"
                ? (BetaMessageParam)new BetaUserMessageParam { Content = t.Content }
                : new BetaAssistantMessageParam { Content = t.Content })
            .ToList();

        BetaMessage response;
        try
        {
            response = await client.Beta.Messages.Create(new MessageCreateParams
            {
                Model = _o.Model,
                MaxTokens = _o.MaxTokens,
                System = system,
                Messages = messages,
                OutputConfig = new BetaOutputConfig
                {
                    Effort = _o.Effort switch { "high" => Effort.High, "medium" => Effort.Medium, _ => Effort.Low },
                    Format = new BetaJsonOutputFormat { Schema = schema },
                },
                // A safety-classifier decline is re-served by the recommended fallback model in the same call.
                Betas = ["server-side-fallback-2026-07-01"],
                Fallbacks = new Default(),
            }, ct);
        }
        catch (AnthropicRateLimitException e)
        {
            throw new AiUnavailableException("AI tutor is busy, please try again in a moment.", e);
        }
        catch (AnthropicServiceException e)
        {
            log.LogError(e, "Claude API error");
            throw new AiUnavailableException("AI tutor is unavailable right now.", e);
        }
        catch (HttpRequestException e)
        {
            throw new AiUnavailableException("AI tutor could not be reached.", e);
        }

        if (response.StopReason == "refusal")
        {
            log.LogWarning("Claude declined: {Category}", response.StopDetails?.Category);
            throw new AiUnavailableException("The AI tutor could not answer that. Please try a different sentence.");
        }
        if (response.StopReason == "max_tokens")
            throw new AiUnavailableException("The AI reply was too long. Please try again.");

        var text = string.Concat(response.Content.Select(b => b.TryPickText(out var t) ? t.Text : ""));
        if (string.IsNullOrWhiteSpace(text)) throw new AiUnavailableException("The AI tutor returned no answer.");
        return text;
    }

    private static Dictionary<string, JsonElement> Schema(object schema) =>
        JsonSerializer.SerializeToElement(schema).EnumerateObject().ToDictionary(p => p.Name, p => p.Value.Clone());
}

/// <summary>Used when no ANTHROPIC_API_KEY is configured: endpoints fall back to rule-based results.</summary>
public class DisabledAiTutor : IAiTutor
{
    public Task<AiEvaluation> EvaluateAnswerAsync(string t, IReadOnlyList<string> a, string u, CancellationToken ct) =>
        throw new AiUnavailableException("AI tutor is not configured on this server.");

    public Task<ConversationTurnResult> ReplyAsync(ScenarioInfo s, string l, IReadOnlyList<ChatTurn> h, CancellationToken ct) =>
        throw new AiUnavailableException("AI tutor is not configured on this server.");
}
