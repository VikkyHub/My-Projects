using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using SpeakEasy.Api.Contracts;
using SpeakEasy.Api.Data;
using SpeakEasy.Api.Domain;
using SpeakEasy.Api.Services;

namespace SpeakEasy.Api.Controllers;

[ApiController]
[Authorize]
[Route("api/notifications")]
public class NotificationsController(AppDbContext db) : ControllerBase
{
    /// <summary>Registers (or re-assigns) an FCM token for the signed-in user.</summary>
    [HttpPost("devices")]
    public async Task<IActionResult> Register(DeviceRequest req, CancellationToken ct)
    {
        var userId = User.UserId();
        var existing = await db.DeviceTokens.FirstOrDefaultAsync(d => d.Token == req.Token, ct);
        if (existing is null)
            db.DeviceTokens.Add(new DeviceToken { UserId = userId, Token = req.Token, Platform = req.Platform });
        else
        {
            existing.UserId = userId;
            existing.LastSeenAt = DateTime.UtcNow;
        }
        await db.SaveChangesAsync(ct);
        return NoContent();
    }

    [HttpDelete("devices/{token}")]
    public async Task<IActionResult> Remove(string token, CancellationToken ct)
    {
        var userId = User.UserId();
        await db.DeviceTokens.Where(d => d.Token == token && d.UserId == userId).ExecuteDeleteAsync(ct);
        return NoContent();
    }
}
