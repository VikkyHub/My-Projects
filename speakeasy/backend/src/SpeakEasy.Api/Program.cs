using System.Security.Claims;
using System.Text;
using System.Threading.RateLimiting;
using Anthropic;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;
using Microsoft.OpenApi.Models;
using SpeakEasy.Api.Ai;
using SpeakEasy.Api.Data;
using SpeakEasy.Api.Options;
using SpeakEasy.Api.Services;

var builder = WebApplication.CreateBuilder(args);
var config = builder.Configuration;

// ---------- Options
builder.Services.Configure<JwtOptions>(config.GetSection(JwtOptions.Section));
builder.Services.Configure<AiOptions>(config.GetSection(AiOptions.Section));
builder.Services.Configure<NotificationOptions>(config.GetSection(NotificationOptions.Section));
var jwt = config.GetSection(JwtOptions.Section).Get<JwtOptions>() ?? new JwtOptions();
if (jwt.Key.Length < 32)
    throw new InvalidOperationException("Jwt:Key must be at least 32 characters (set the Jwt__Key environment variable).");

// ---------- Data
builder.Services.AddDbContext<AppDbContext>(o =>
{
    var cs = config.GetConnectionString("Postgres");
    if (!string.IsNullOrWhiteSpace(cs)) o.UseNpgsql(cs);
});
builder.Services.AddScoped<ContentSeeder>();

// Redis is optional: without it an in-memory cache is used (fine for a single instance).
var redis = config.GetConnectionString("Redis");
if (!string.IsNullOrWhiteSpace(redis))
    builder.Services.AddStackExchangeRedisCache(o => { o.Configuration = redis; o.InstanceName = "speakeasy:"; });
else
    builder.Services.AddDistributedMemoryCache();
builder.Services.AddOutputCache(o => o.AddPolicy("content", p => p.Expire(TimeSpan.FromMinutes(30))));

// ---------- Auth
builder.Services.AddSingleton<TokenService>();
builder.Services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme).AddJwtBearer(o =>
{
    o.MapInboundClaims = false;
    o.TokenValidationParameters = new TokenValidationParameters
    {
        ValidIssuer = jwt.Issuer,
        ValidAudience = jwt.Audience,
        IssuerSigningKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(jwt.Key)),
        ClockSkew = TimeSpan.FromMinutes(2),
    };
});
builder.Services.AddAuthorization();

// ---------- AI (Claude). The key stays on the server, never in the app.
var anthropicKey = config["Anthropic:ApiKey"] ?? Environment.GetEnvironmentVariable("ANTHROPIC_API_KEY");
if (!string.IsNullOrWhiteSpace(anthropicKey))
{
    builder.Services.AddSingleton(new AnthropicClient { ApiKey = anthropicKey });
    builder.Services.AddSingleton<IAiTutor, ClaudeAiTutor>();
}
else
{
    builder.Services.AddSingleton<IAiTutor, DisabledAiTutor>();
}

// AI calls cost money: per-user limits for signed-in learners, stricter per-IP limits for guests.
builder.Services.AddRateLimiter(o =>
{
    o.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
    o.AddPolicy("ai", ctx =>
    {
        var userId = ctx.User.FindFirstValue("sub");
        return userId is not null
            ? RateLimitPartition.GetTokenBucketLimiter("u:" + userId, _ => new TokenBucketRateLimiterOptions
            {
                TokenLimit = 30, TokensPerPeriod = 30, ReplenishmentPeriod = TimeSpan.FromMinutes(1), QueueLimit = 0,
            })
            : RateLimitPartition.GetTokenBucketLimiter("ip:" + ctx.Connection.RemoteIpAddress, _ => new TokenBucketRateLimiterOptions
            {
                TokenLimit = 10, TokensPerPeriod = 10, ReplenishmentPeriod = TimeSpan.FromMinutes(1), QueueLimit = 0,
            });
    });
});

// ---------- Push notifications
builder.Services.AddHostedService<DailyReminderService>();

// ---------- Web
builder.Services.AddControllers();
builder.Services.AddProblemDetails();
builder.Services.AddHealthChecks().AddDbContextCheck<AppDbContext>();
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen(c =>
{
    c.SwaggerDoc("v1", new OpenApiInfo { Title = "SpeakEasy API", Version = "v1" });
    c.AddSecurityDefinition("Bearer", new OpenApiSecurityScheme
    {
        Type = SecuritySchemeType.Http, Scheme = "bearer", BearerFormat = "JWT", In = ParameterLocation.Header,
    });
    c.AddSecurityRequirement(new OpenApiSecurityRequirement
    {
        [new OpenApiSecurityScheme { Reference = new OpenApiReference { Type = ReferenceType.SecurityScheme, Id = "Bearer" } }] = [],
    });
});

var app = builder.Build();

// ---------- Database migrate + content seed
if (config.GetValue("Database:MigrateOnStartup", true))
{
    using var scope = app.Services.CreateScope();
    var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
    if (db.Database.IsRelational()) await db.Database.MigrateAsync();
    else await db.Database.EnsureCreatedAsync();
    await scope.ServiceProvider.GetRequiredService<ContentSeeder>().SeedAsync();
}

app.UseExceptionHandler();
if (app.Environment.IsDevelopment())
{
    app.UseSwagger();
    app.UseSwaggerUI();
}
app.UseAuthentication();
app.UseAuthorization();
app.UseRateLimiter();
app.UseOutputCache();
app.MapControllers();
app.MapHealthChecks("/health");

app.Run();

public partial class Program;
