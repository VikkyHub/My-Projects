using System.Text.Json.Nodes;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.OutputCaching;
using Microsoft.EntityFrameworkCore;
using SpeakEasy.Api.Data;

namespace SpeakEasy.Api.Controllers;

/// <summary>
/// Read-only learning content. The app ships the same content offline and can
/// compare <c>/version</c> to download updates. Responses are output-cached.
/// </summary>
[ApiController]
[Route("api/content")]
[OutputCache(PolicyName = "content")]
public class ContentController(AppDbContext db) : ControllerBase
{
    [HttpGet("version")]
    public async Task<IActionResult> Version(CancellationToken ct)
    {
        var v = await db.ContentVersions.OrderByDescending(x => x.Id).FirstOrDefaultAsync(ct);
        return Ok(new
        {
            hash = v?.Hash,
            updatedAt = v?.UpdatedAt,
            words = await db.VocabularyWords.CountAsync(ct),
            phrases = await db.Phrases.CountAsync(ct),
        });
    }

    [HttpGet("vocabulary/categories")]
    public async Task<IActionResult> Categories(CancellationToken ct) =>
        Ok(await db.VocabularyCategories.OrderBy(c => c.SortOrder)
            .Select(c => new { c.Id, c.Name, c.NameTe, c.Icon, wordCount = c.Words.Count })
            .ToListAsync(ct));

    /// <summary>Paged word list, optionally filtered by category or search text (English or Telugu).</summary>
    [HttpGet("vocabulary")]
    public async Task<IActionResult> Words(string? category, string? q, int page = 1, int pageSize = 50, CancellationToken ct = default)
    {
        pageSize = Math.Clamp(pageSize, 1, 200);
        page = Math.Max(1, page);
        var query = db.VocabularyWords.AsNoTracking();
        if (!string.IsNullOrWhiteSpace(category)) query = query.Where(w => w.CategoryId == category);
        if (!string.IsNullOrWhiteSpace(q))
        {
            var term = q.Trim().ToLower();
            query = query.Where(w => w.English.ToLower().Contains(term) || w.Telugu.Contains(term));
        }
        var total = await query.CountAsync(ct);
        var items = await query.OrderBy(w => w.CategoryId).ThenBy(w => w.Id)
            .Skip((page - 1) * pageSize).Take(pageSize)
            .Select(w => new { id = w.CategoryId + ":" + w.English, en = w.English, te = w.Telugu, pron = w.Pronunciation, example = w.Example, category = w.CategoryId, audioUrl = w.AudioUrl })
            .ToListAsync(ct);
        return Ok(new { total, page, pageSize, items });
    }

    [HttpGet("lessons")]
    public async Task<IActionResult> Lessons(string? module, CancellationToken ct)
    {
        var q = db.PhraseLessons.AsNoTracking();
        if (!string.IsNullOrWhiteSpace(module)) q = q.Where(l => l.Module == module);
        return Ok(await q.OrderBy(l => l.SortOrder)
            .Select(l => new { l.Id, l.Module, l.Title, l.TitleTe, l.Intro, phraseCount = l.Phrases.Count })
            .ToListAsync(ct));
    }

    [HttpGet("lessons/{id}")]
    public async Task<IActionResult> Lesson(string id, CancellationToken ct)
    {
        var l = await db.PhraseLessons.AsNoTracking().Include(x => x.Phrases).FirstOrDefaultAsync(x => x.Id == id, ct);
        if (l is null) return NotFound();
        return Ok(new
        {
            l.Id, l.Module, l.Title, l.TitleTe, l.Intro,
            items = l.Phrases.OrderBy(p => p.SortOrder).Select(p => new
            {
                p.Id, te = p.Telugu, en = p.English, pron = p.Pronunciation, alt = p.Alternatives, p.Usage, p.Level, p.Tense,
            }),
        });
    }

    /// <summary>Random speaking drills, optionally by level (1 beginner – 3 advanced).</summary>
    [HttpGet("speaking-drills")]
    [OutputCache(NoStore = true)]
    public async Task<IActionResult> Drills(int? level, int count = 10, CancellationToken ct = default)
    {
        count = Math.Clamp(count, 1, 50);
        var q = db.Phrases.AsNoTracking().Where(p => p.Tense != null);
        if (level is not null) q = q.Where(p => p.Level == level);
        var all = await q.Select(p => new { p.Id, te = p.Telugu, en = p.English, pron = p.Pronunciation, alt = p.Alternatives, p.Level, p.Tense }).ToListAsync(ct);
        return Ok(all.OrderBy(_ => Random.Shared.Next()).Take(count));
    }

    [HttpGet("grammar")] public Task<IActionResult> Grammar(CancellationToken ct) => Docs("grammar", ct);
    [HttpGet("tenses")] public Task<IActionResult> Tenses(CancellationToken ct) => Docs("tense", ct);
    [HttpGet("scenarios")] public Task<IActionResult> Scenarios(CancellationToken ct) => Docs("scenario", ct);

    private async Task<IActionResult> Docs(string kind, CancellationToken ct)
    {
        var docs = await db.ContentDocuments.AsNoTracking().Where(d => d.Kind == kind).OrderBy(d => d.SortOrder).Select(d => d.Json).ToListAsync(ct);
        return Content(new JsonArray(docs.Select(j => JsonNode.Parse(j)).ToArray()).ToJsonString(), "application/json");
    }
}
