using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using SpeakEasy.Api.Ai;
using SpeakEasy.Api.Data;

namespace SpeakEasy.Api.Tests;

public class FakeTutor : IAiTutor
{
    public bool Fail { get; set; }
    public int Calls { get; private set; }

    public Task<AiEvaluation> EvaluateAnswerAsync(string t, IReadOnlyList<string> a, string u, CancellationToken ct)
    {
        Calls++;
        if (Fail) throw new AiUnavailableException("down");
        return Task.FromResult(new AiEvaluation(true, false, 90, "I went to the cinema yesterday.", "I went to the movies yesterday.",
            "సరైనదే! మీ వాక్యం అర్థవంతంగా ఉంది.", []));
    }

    public Task<ConversationTurnResult> ReplyAsync(ScenarioInfo s, string level, IReadOnlyList<ChatTurn> h, CancellationToken ct)
    {
        Calls++;
        return Task.FromResult(new ConversationTurnResult($"[{s.Id}] What do you do on weekends?",
            new TurnFeedback(true, "I am fine.", "'am' చేర్చాలి.", null), "intermediate"));
    }
}

public class ApiFactory : WebApplicationFactory<Program>
{
    public FakeTutor Tutor { get; } = new();
    private readonly string _db = Guid.NewGuid().ToString();

    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        builder.UseEnvironment("Testing");
        builder.UseSetting("Jwt:Key", "test-key-0123456789-0123456789-0123456789");
        builder.UseSetting("ConnectionStrings:Postgres", "");
        builder.UseSetting("ConnectionStrings:Redis", "");
        builder.ConfigureServices(s =>
        {
            s.Remove(s.Single(d => d.ServiceType == typeof(DbContextOptions<AppDbContext>)));
            s.AddDbContext<AppDbContext>(o => o.UseInMemoryDatabase(_db));
            s.Remove(s.Single(d => d.ServiceType == typeof(IAiTutor)));
            s.AddSingleton<IAiTutor>(Tutor);
        });
    }
}

public class ApiTests(ApiFactory factory) : IClassFixture<ApiFactory>
{
    private readonly HttpClient _client = factory.CreateClient();

    private async Task<string> Register(string email)
    {
        var res = await _client.PostAsJsonAsync("/api/auth/register", new { name = "Sita", email, password = "password123" });
        res.EnsureSuccessStatusCode();
        return (await res.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("token").GetString()!;
    }

    [Fact]
    public async Task ContentIsSeededFromSharedJson()
    {
        var v = await _client.GetFromJsonAsync<JsonElement>("/api/content/version");
        Assert.True(v.GetProperty("words").GetInt32() >= 1000);
        var tenses = await _client.GetFromJsonAsync<JsonElement>("/api/content/tenses");
        Assert.Equal(12, tenses.GetArrayLength());
        var cats = await _client.GetFromJsonAsync<JsonElement>("/api/content/vocabulary/categories");
        Assert.Equal(23, cats.GetArrayLength());
    }

    [Fact]
    public async Task RegisterLoginMeAndSync()
    {
        var token = await Register("sita@example.com");
        var login = await _client.PostAsJsonAsync("/api/auth/login", new { email = "SITA@example.com", password = "password123" });
        Assert.Equal(HttpStatusCode.OK, login.StatusCode);

        var req = new HttpRequestMessage(HttpMethod.Post, "/api/progress/sync")
        {
            Content = JsonContent.Create(new
            {
                xp = 40, currentStreak = 2, bestStreak = 2, lastActiveDay = "2026-12-10",
                wordsLearned = new[] { "daily:water" }, lessonsCompleted = new[] { "alphabet" },
                speakingSeconds = 60, dailyGoalMinutes = 10, quizzesTaken = 1, quizCorrect = 3, quizTotal = 5,
                speakingAttempts = 2, speakingCorrect = 1,
            }),
        };
        req.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        var synced = await (await _client.SendAsync(req)).Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal(40, synced.GetProperty("xp").GetInt32());
        Assert.Equal("daily:water", synced.GetProperty("wordsLearned")[0].GetString());

        Assert.Equal(HttpStatusCode.Unauthorized, (await _client.GetAsync("/api/progress")).StatusCode);
    }

    [Fact]
    public async Task EvaluateUsesRulesForExactAndAiForParaphrase()
    {
        var before = factory.Tutor.Calls;
        var exact = await _client.PostAsJsonAsync("/api/practice/evaluate", new
        {
            teluguSentence = "నేను నిన్న సినిమా చూశాను.", acceptedAnswers = new[] { "I watched a movie yesterday." }, userAnswer = "I watched a movie yesterday",
        });
        Assert.Equal("rules", (await exact.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("source").GetString());
        Assert.Equal(before, factory.Tutor.Calls);

        var para = await _client.PostAsJsonAsync("/api/practice/evaluate", new
        {
            teluguSentence = "నేను నిన్న సినిమా చూశాను.", acceptedAnswers = new[] { "I watched a movie yesterday." }, userAnswer = "I went to the cinema yesterday",
        });
        var body = await para.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal("ai", body.GetProperty("source").GetString());
        Assert.True(body.GetProperty("isCorrect").GetBoolean());
    }

    [Fact]
    public async Task ConversationReturnsReplyFeedbackAndLevel()
    {
        var res = await _client.PostAsJsonAsync("/api/conversation/reply", new
        {
            scenarioId = "friends", level = "beginner",
            messages = new[] { new { role = "assistant", content = "Hey! How have you been?" }, new { role = "user", content = "I fine" } },
        });
        Assert.Equal(HttpStatusCode.OK, res.StatusCode);
        var body = await res.Content.ReadFromJsonAsync<JsonElement>();
        Assert.StartsWith("[friends]", body.GetProperty("reply").GetString());
        Assert.True(body.GetProperty("feedback").GetProperty("hasMistake").GetBoolean());

        var unknown = await _client.PostAsJsonAsync("/api/conversation/reply", new
        {
            scenarioId = "nope", level = "beginner", messages = new[] { new { role = "user", content = "hi" } },
        });
        Assert.Equal(HttpStatusCode.NotFound, unknown.StatusCode);
    }
}

public class AiFallbackTests
{
    [Fact]
    public async Task EvaluateFallsBackToRulesWhenAiIsDown()
    {
        await using var factory = new ApiFactory();
        factory.Tutor.Fail = true;
        var client = factory.CreateClient();
        var res = await client.PostAsJsonAsync("/api/practice/evaluate", new
        {
            teluguSentence = "నేను నిన్న సినిమా చూశాను.",
            acceptedAnswers = new[] { "I watched a movie yesterday." },
            userAnswer = "I am watching movie yesterday",
        });
        var body = await res.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal("rules", body.GetProperty("source").GetString());
        Assert.False(body.GetProperty("isCorrect").GetBoolean());
        Assert.Contains("Past Simple Tense", body.GetProperty("explanationTe").GetString());
    }
}
