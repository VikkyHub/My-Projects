namespace SpeakEasy.Api.Domain;

public class User
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public required string Name { get; set; }
    public required string Email { get; set; }
    public required string PasswordHash { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public UserProgress? Progress { get; set; }
    public List<DeviceToken> Devices { get; set; } = [];
}

/// <summary>Learning progress. Sets are stored as PostgreSQL text[] arrays.</summary>
public class UserProgress
{
    public Guid UserId { get; set; }
    public int Xp { get; set; }
    public int CurrentStreak { get; set; }
    public int BestStreak { get; set; }
    public DateOnly? LastActiveDay { get; set; }
    public List<string> WordsLearned { get; set; } = [];
    public List<string> LessonsCompleted { get; set; } = [];
    public int SpeakingSeconds { get; set; }
    public int DailyGoalMinutes { get; set; } = 10;
    public int QuizzesTaken { get; set; }
    public int QuizCorrect { get; set; }
    public int QuizTotal { get; set; }
    public int SpeakingAttempts { get; set; }
    public int SpeakingCorrect { get; set; }
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
}

public class DeviceToken
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid UserId { get; set; }
    public required string Token { get; set; }
    public string Platform { get; set; } = "android";
    public DateTime LastSeenAt { get; set; } = DateTime.UtcNow;
}

// ---------- Content (seeded from mobile/assets/content/*.json) ----------

public class VocabularyCategory
{
    public required string Id { get; set; }
    public required string Name { get; set; }
    public required string NameTe { get; set; }
    public required string Icon { get; set; }
    public int SortOrder { get; set; }
    public List<VocabularyWord> Words { get; set; } = [];
}

public class VocabularyWord
{
    public int Id { get; set; }
    public required string CategoryId { get; set; }
    public required string English { get; set; }
    public required string Telugu { get; set; }
    public required string Pronunciation { get; set; }
    public required string Example { get; set; }
    /// <summary>Optional pre-recorded audio; the app falls back to on-device TTS.</summary>
    public string? AudioUrl { get; set; }
}

public class PhraseLesson
{
    public required string Id { get; set; }
    /// <summary>basics | spoken</summary>
    public required string Module { get; set; }
    public required string Title { get; set; }
    public required string TitleTe { get; set; }
    public string? Intro { get; set; }
    public int SortOrder { get; set; }
    public List<Phrase> Phrases { get; set; } = [];
}

public class Phrase
{
    public required string Id { get; set; }
    public required string LessonId { get; set; }
    public required string Telugu { get; set; }
    public required string English { get; set; }
    public required string Pronunciation { get; set; }
    public List<string> Alternatives { get; set; } = [];
    public string? Usage { get; set; }
    public int Level { get; set; } = 1;
    public string? Tense { get; set; }
    public int SortOrder { get; set; }
}

/// <summary>
/// Grammar topics, tenses and scenarios keep their nested structure as a
/// jsonb document: they are always read whole, never queried by inner field.
/// </summary>
public class ContentDocument
{
    /// <summary>e.g. grammar:nouns, tense:simple_past, scenario:office</summary>
    public required string Id { get; set; }
    public required string Kind { get; set; }
    public required string Json { get; set; }
    public int SortOrder { get; set; }
}

public class ContentVersion
{
    public int Id { get; set; }
    public required string Hash { get; set; }
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
}
