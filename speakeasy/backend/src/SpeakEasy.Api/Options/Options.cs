namespace SpeakEasy.Api.Options;

public class JwtOptions
{
    public const string Section = "Jwt";
    public string Issuer { get; set; } = "speakeasy";
    public string Audience { get; set; } = "speakeasy-app";
    /// <summary>At least 32 characters. Set via environment variable Jwt__Key in production.</summary>
    public string Key { get; set; } = "";
    public int ExpiryDays { get; set; } = 30;
}

public class AiOptions
{
    public const string Section = "Ai";
    /// <summary>Claude model id. Default: Claude Opus 5.5. claude-haiku-5-5 is a much cheaper option at scale.</summary>
    public string Model { get; set; } = "claude-opus-5-5";
    /// <summary>low | medium | high. Short tutoring replies do well at low.</summary>
    public string Effort { get; set; } = "low";
    public int MaxTokens { get; set; } = 2048;
    /// <summary>Max conversation turns sent to the model (older turns are trimmed).</summary>
    public int MaxHistoryMessages { get; set; } = 20;
}

public class NotificationOptions
{
    public const string Section = "Notifications";
    /// <summary>Path to a Firebase service-account JSON. Empty disables push.</summary>
    public string? FirebaseCredentialsPath { get; set; }
    /// <summary>Daily reminder time, India Standard Time (HH:mm).</summary>
    public string DailyReminderTimeIst { get; set; } = "19:30";
}
