using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using Microsoft.EntityFrameworkCore;
using SpeakEasy.Api.Domain;

namespace SpeakEasy.Api.Data;

/// <summary>
/// Loads learning content from the JSON files shared with the mobile app
/// (mobile/assets/content). Re-seeds only when the files' hash changes, so
/// adding words to vocabulary.json and redeploying is all it takes to grow
/// the dictionary to 1,000+ words.
/// </summary>
public class ContentSeeder(AppDbContext db, IWebHostEnvironment env, ILogger<ContentSeeder> log)
{
    public static readonly string[] Files = ["basics", "spoken", "grammar", "tenses", "vocabulary", "scenarios"];

    public string ContentDirectory => Path.Combine(env.ContentRootPath, "Content");

    public async Task SeedAsync(CancellationToken ct = default)
    {
        var dir = Directory.Exists(ContentDirectory) ? ContentDirectory : Path.Combine(AppContext.BaseDirectory, "Content");
        var raw = Files.ToDictionary(f => f, f => File.ReadAllText(Path.Combine(dir, $"{f}.json")));
        var hash = Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(string.Concat(Files.Select(f => raw[f])))))[..16];

        var current = await db.ContentVersions.OrderByDescending(v => v.Id).FirstOrDefaultAsync(ct);
        if (current?.Hash == hash)
        {
            log.LogInformation("Content up to date ({Hash})", hash);
            return;
        }

        var json = raw.ToDictionary(kv => kv.Key, kv => JsonNode.Parse(kv.Value)!.AsObject());
        await using var tx = db.Database.IsRelational() ? await db.Database.BeginTransactionAsync(ct) : null;

        db.Phrases.RemoveRange(db.Phrases);
        db.PhraseLessons.RemoveRange(db.PhraseLessons);
        db.VocabularyWords.RemoveRange(db.VocabularyWords);
        db.VocabularyCategories.RemoveRange(db.VocabularyCategories);
        db.ContentDocuments.RemoveRange(db.ContentDocuments);
        await db.SaveChangesAsync(ct);

        // Vocabulary
        var order = 0;
        foreach (var c in json["vocabulary"]["categories"]!.AsArray())
        {
            var cat = new VocabularyCategory
            {
                Id = Str(c, "id"), Name = Str(c, "name"), NameTe = Str(c, "nameTe"), Icon = Str(c, "icon"), SortOrder = order++,
            };
            foreach (var w in c!["words"]!.AsArray())
            {
                var a = w!.AsArray();
                cat.Words.Add(new VocabularyWord
                {
                    CategoryId = cat.Id, English = (string)a[0]!, Telugu = (string)a[1]!,
                    Pronunciation = (string)a[2]!, Example = (string)a[3]!,
                });
            }
            db.VocabularyCategories.Add(cat);
        }

        // Phrase lessons (basics + daily spoken English)
        order = 0;
        foreach (var (module, lessons) in new[] { ("basics", json["basics"]["lessons"]!), ("spoken", json["spoken"]["lessons"]!) })
        {
            foreach (var l in lessons.AsArray())
            {
                var lesson = new PhraseLesson
                {
                    Id = Str(l, "id"), Module = module, Title = Str(l, "title"), TitleTe = Str(l, "titleTe"),
                    Intro = (string?)l!["intro"], SortOrder = order++,
                };
                var i = 0;
                foreach (var p in l["items"]!.AsArray())
                {
                    lesson.Phrases.Add(new Phrase
                    {
                        Id = (string?)p!["id"] ?? $"{lesson.Id}-{i}",
                        LessonId = lesson.Id,
                        Telugu = Str(p, "te"),
                        English = Str(p, "en"),
                        Pronunciation = (string?)p["pron"] ?? "",
                        Alternatives = p["alt"]?.AsArray().Select(x => (string)x!).ToList() ?? [],
                        Usage = (string?)p["usage"],
                        Level = (int?)p["level"] ?? 1,
                        Tense = (string?)p["tense"],
                        SortOrder = i++,
                    });
                }
                db.PhraseLessons.Add(lesson);
            }
        }

        // Structured documents
        void Docs(string kind, JsonNode? arr)
        {
            var n = 0;
            foreach (var d in arr!.AsArray())
                db.ContentDocuments.Add(new ContentDocument
                {
                    Id = $"{kind}:{Str(d, "id")}", Kind = kind, Json = d!.ToJsonString(), SortOrder = n++,
                });
        }
        Docs("grammar", json["grammar"]["topics"]);
        Docs("tense", json["tenses"]["tenses"]);
        Docs("scenario", json["scenarios"]["scenarios"]);
        Docs("level", json["scenarios"]["levels"]);
        // Basics alphabet is small and fixed: keep as one document.
        db.ContentDocuments.Add(new ContentDocument { Id = "basics:alphabet", Kind = "alphabet", Json = json["basics"]["alphabet"]!.ToJsonString() });

        db.ContentVersions.Add(new ContentVersion { Hash = hash });
        await db.SaveChangesAsync(ct);
        if (tx is not null) await tx.CommitAsync(ct);
        log.LogInformation("Seeded content version {Hash}", hash);
    }

    private static string Str(JsonNode? n, string key) =>
        (string?)n?[key] ?? throw new JsonException($"Missing '{key}' in content JSON");
}
