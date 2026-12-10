using System.ComponentModel.DataAnnotations;

namespace SpeakEasy.Api.Contracts;

public record RegisterRequest(
    [Required, StringLength(100, MinimumLength = 2)] string Name,
    [Required, EmailAddress, StringLength(256)] string Email,
    [Required, StringLength(128, MinimumLength = 8)] string Password);

public record LoginRequest([Required, EmailAddress] string Email, [Required] string Password);

public record UserDto(Guid Id, string Name, string Email);

public record AuthResponse(string Token, UserDto User);

/// <summary>Same shape as the app's UserProgress.toJson().</summary>
public record ProgressDto(
    int Xp,
    int CurrentStreak,
    int BestStreak,
    string? LastActiveDay,
    List<string> WordsLearned,
    List<string> LessonsCompleted,
    int SpeakingSeconds,
    int DailyGoalMinutes,
    int QuizzesTaken,
    int QuizCorrect,
    int QuizTotal,
    int SpeakingAttempts,
    int SpeakingCorrect);

public record EvaluateRequest(
    [Required, StringLength(500)] string TeluguSentence,
    [Required, MinLength(1), MaxLength(20)] List<string> AcceptedAnswers,
    [Required, StringLength(500)] string UserAnswer,
    string? ExpectedTense = null);

public record IssueDto(string Title, string ExplanationTe);

public record EvaluateResponse(
    bool IsCorrect,
    bool IsPerfect,
    int Score,
    string CorrectSentence,
    string? NaturalAlternative,
    string ExplanationTe,
    List<IssueDto> Issues,
    /// <summary>ai | rules</summary>
    string Source);

public record ChatMessageDto([Required] string Role, [Required, StringLength(1000)] string Content);

public record ConversationRequest(
    [Required] string ScenarioId,
    string Level,
    [Required, MinLength(1), MaxLength(60)] List<ChatMessageDto> Messages);

public record FeedbackDto(bool HasMistake, string? Corrected, string? ExplanationTe, string? NaturalAlternative);

public record ConversationResponse(string Reply, FeedbackDto Feedback, string SuggestedLevel);

public record DeviceRequest([Required, StringLength(4096)] string Token, string Platform = "android");
