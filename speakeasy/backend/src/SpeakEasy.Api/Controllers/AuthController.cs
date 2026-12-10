using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using SpeakEasy.Api.Contracts;
using SpeakEasy.Api.Data;
using SpeakEasy.Api.Domain;
using SpeakEasy.Api.Services;

namespace SpeakEasy.Api.Controllers;

[ApiController]
[Route("api/auth")]
public class AuthController(AppDbContext db, TokenService tokens) : ControllerBase
{
    [HttpPost("register")]
    public async Task<ActionResult<AuthResponse>> Register(RegisterRequest req, CancellationToken ct)
    {
        var email = req.Email.Trim().ToLowerInvariant();
        if (await db.Users.AnyAsync(u => u.Email == email, ct))
            return Conflict(new { error = "An account with this email already exists." });

        var user = new User { Name = req.Name.Trim(), Email = email, PasswordHash = PasswordHasher.Hash(req.Password) };
        user.Progress = new UserProgress { UserId = user.Id };
        db.Users.Add(user);
        await db.SaveChangesAsync(ct);
        return Ok(new AuthResponse(tokens.Create(user), new UserDto(user.Id, user.Name, user.Email)));
    }

    [HttpPost("login")]
    public async Task<ActionResult<AuthResponse>> Login(LoginRequest req, CancellationToken ct)
    {
        var email = req.Email.Trim().ToLowerInvariant();
        var user = await db.Users.FirstOrDefaultAsync(u => u.Email == email, ct);
        if (user is null || !PasswordHasher.Verify(req.Password, user.PasswordHash))
            return Unauthorized(new { error = "Incorrect email or password." });
        return Ok(new AuthResponse(tokens.Create(user), new UserDto(user.Id, user.Name, user.Email)));
    }

    [Authorize]
    [HttpGet("me")]
    public async Task<ActionResult<UserDto>> Me(CancellationToken ct)
    {
        var user = await db.Users.FindAsync([User.UserId()], ct);
        return user is null ? Unauthorized() : new UserDto(user.Id, user.Name, user.Email);
    }
}
