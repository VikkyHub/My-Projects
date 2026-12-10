using SpeakEasy.Api.Ai;
using SpeakEasy.Api.Services;

namespace SpeakEasy.Api.Tests;

/// <summary>Mirrors mobile/test/answer_evaluator_test.dart so both ports agree.</summary>
public class AnswerEvaluatorTests
{
    private static readonly string[] Movie = ["I watched a movie yesterday.", "I saw a movie yesterday.", "Yesterday I watched a movie."];

    [Fact]
    public void ExactAnswerIsCorrect() => Assert.Equal(Verdict.Correct, AnswerEvaluator.Evaluate("i watched a movie yesterday", Movie).Verdict);

    [Fact]
    public void AlternativeAnswerIsAccepted() => Assert.Equal(Verdict.Correct, AnswerEvaluator.Evaluate("Yesterday I watched a movie", Movie).Verdict);

    [Theory]
    [InlineData("I'm going home", "I am going home.")]
    [InlineData("The meeting starts at 10", "The meeting starts at ten.")]
    [InlineData("I don’t know", "I do not know.")]
    public void NormalisesContractionsAndNumbers(string said, string expected) =>
        Assert.Equal(Verdict.Correct, AnswerEvaluator.Evaluate(said, [expected]).Verdict);

    [Fact]
    public void SpecExample_TenseAndArticleExplainedInTelugu()
    {
        var r = AnswerEvaluator.Evaluate("I am watching movie yesterday", Movie, "simple_past");
        Assert.Equal(Verdict.Incorrect, r.Verdict);
        Assert.Equal("I watched a movie yesterday.", r.CorrectSentence);
        Assert.Contains(r.Issues, i => i.Kind == "tense" && i.ExplanationTe.Contains("Past Simple Tense"));
        Assert.Contains(r.Issues, i => i.Kind == "article");
    }

    [Fact]
    public void HarmlessDifferencesAreAcceptable() =>
        Assert.NotEqual(Verdict.Incorrect, AnswerEvaluator.Evaluate("please switch off the light now", ["Switch off the light."]).Verdict);

    [Theory]
    [InlineData("she go to school", "agreement")]
    [InlineData("did you went there", "verbForm")]
    [InlineData("he is a honest man", "article")]
    [InlineData("where you are going", "wordOrder")]
    [InlineData("you must to come", "verbForm")]
    public void DetectsCommonMistakes(string sentence, string kind) =>
        Assert.Contains(AnswerEvaluator.CheckGrammar(AnswerEvaluator.Tokens(sentence)), i => i.Kind == kind);

    [Fact]
    public void UniversityTakesA() => Assert.Empty(AnswerEvaluator.CheckGrammar(AnswerEvaluator.Tokens("she is a university student")));

    [Fact]
    public void EmptyAnswerScoresZero() => Assert.Equal(0, AnswerEvaluator.Evaluate("  ", Movie).Score);

    [Theory]
    [InlineData("beginner", "advanced", "intermediate")]
    [InlineData("advanced", "beginner", "intermediate")]
    [InlineData("intermediate", "intermediate", "intermediate")]
    [InlineData("beginner", "nonsense", "beginner")]
    public void LevelChangesAtMostOneStep(string current, string suggested, string expected) =>
        Assert.Equal(expected, Levels.Clamp(current, suggested));

    [Fact]
    public void HistoryIsMergedTrimmedAndStartsWithUser()
    {
        var h = ClaudeAiTutor.PrepareHistory(
        [
            new("assistant", "Hi! How are you?"),
            new("user", "I am fine"),
            new("user", "and you?"),
            new("assistant", "Great!"),
            new("user", "Nice"),
        ], max: 20);
        Assert.Equal("user", h[0].Role);
        Assert.Equal("I am fine\nand you?", h[0].Content);
        Assert.Equal(3, h.Count);
        Assert.Throws<ArgumentException>(() => ClaudeAiTutor.PrepareHistory([new("assistant", "hi")], 20));
    }
}
