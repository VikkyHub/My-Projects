using Microsoft.EntityFrameworkCore;
using SpeakEasy.Api.Domain;

namespace SpeakEasy.Api.Data;

public class AppDbContext(DbContextOptions<AppDbContext> options) : DbContext(options)
{
    public DbSet<User> Users => Set<User>();
    public DbSet<UserProgress> Progress => Set<UserProgress>();
    public DbSet<DeviceToken> DeviceTokens => Set<DeviceToken>();
    public DbSet<VocabularyCategory> VocabularyCategories => Set<VocabularyCategory>();
    public DbSet<VocabularyWord> VocabularyWords => Set<VocabularyWord>();
    public DbSet<PhraseLesson> PhraseLessons => Set<PhraseLesson>();
    public DbSet<Phrase> Phrases => Set<Phrase>();
    public DbSet<ContentDocument> ContentDocuments => Set<ContentDocument>();
    public DbSet<ContentVersion> ContentVersions => Set<ContentVersion>();

    protected override void OnModelCreating(ModelBuilder b)
    {
        b.Entity<User>(e =>
        {
            e.HasIndex(u => u.Email).IsUnique();
            e.Property(u => u.Email).HasMaxLength(256);
            e.Property(u => u.Name).HasMaxLength(100);
            e.HasOne(u => u.Progress).WithOne().HasForeignKey<UserProgress>(p => p.UserId).OnDelete(DeleteBehavior.Cascade);
            e.HasMany(u => u.Devices).WithOne().HasForeignKey(d => d.UserId).OnDelete(DeleteBehavior.Cascade);
        });
        b.Entity<UserProgress>().HasKey(p => p.UserId);
        b.Entity<DeviceToken>().HasIndex(d => d.Token).IsUnique();

        b.Entity<VocabularyCategory>().HasMany(c => c.Words).WithOne().HasForeignKey(w => w.CategoryId);
        b.Entity<VocabularyWord>(e =>
        {
            e.HasIndex(w => new { w.CategoryId, w.English }).IsUnique();
            e.HasIndex(w => w.English);
        });
        b.Entity<PhraseLesson>().HasMany(l => l.Phrases).WithOne().HasForeignKey(p => p.LessonId);
        b.Entity<Phrase>().HasIndex(p => p.Level);

        var doc = b.Entity<ContentDocument>();
        doc.HasIndex(d => d.Kind);
        if (Database.IsNpgsql()) doc.Property(d => d.Json).HasColumnType("jsonb");
    }
}
