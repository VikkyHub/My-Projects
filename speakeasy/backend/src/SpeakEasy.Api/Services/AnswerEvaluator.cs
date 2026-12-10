using System.Text.RegularExpressions;

namespace SpeakEasy.Api.Services;

public enum Verdict { Correct, Acceptable, Incorrect }

public record GrammarIssue(string Kind, string Title, string ExplanationTe);

public record EvaluationResult(
    Verdict Verdict,
    int Score,
    string UserSentence,
    string CorrectSentence,
    IReadOnlyList<GrammarIssue> Issues,
    IReadOnlyList<string> MissingWords,
    IReadOnlyList<string> ExtraWords);

/// <summary>
/// Rule-based answer checker. Port of mobile/lib/features/speak/answer_evaluator.dart
/// (keep the two in sync). Used as the offline/AI-failure fallback and as a
/// cheap pre-check: exact or near-exact answers never reach the AI.
/// </summary>
public static partial class AnswerEvaluator
{
    private static readonly Dictionary<string, string> Contractions = new()
    {
        ["i'm"] = "i am", ["you're"] = "you are", ["we're"] = "we are", ["they're"] = "they are",
        ["he's"] = "he is", ["she's"] = "she is", ["it's"] = "it is", ["that's"] = "that is",
        ["what's"] = "what is", ["where's"] = "where is", ["there's"] = "there is", ["who's"] = "who is",
        ["let's"] = "let us", ["don't"] = "do not", ["doesn't"] = "does not", ["didn't"] = "did not",
        ["isn't"] = "is not", ["aren't"] = "are not", ["wasn't"] = "was not", ["weren't"] = "were not",
        ["haven't"] = "have not", ["hasn't"] = "has not", ["hadn't"] = "had not", ["won't"] = "will not",
        ["can't"] = "can not", ["cannot"] = "can not", ["couldn't"] = "could not", ["shouldn't"] = "should not",
        ["wouldn't"] = "would not", ["i've"] = "i have", ["you've"] = "you have", ["we've"] = "we have",
        ["they've"] = "they have", ["i'll"] = "i will", ["you'll"] = "you will", ["he'll"] = "he will",
        ["she'll"] = "she will", ["we'll"] = "we will", ["they'll"] = "they will", ["it'll"] = "it will",
        ["i'd"] = "i would", ["you'd"] = "you would", ["o'clock"] = "oclock",
    };

    private static readonly Dictionary<string, string> Numbers = new()
    {
        ["1"] = "one", ["2"] = "two", ["3"] = "three", ["4"] = "four", ["5"] = "five", ["6"] = "six", ["7"] = "seven",
        ["8"] = "eight", ["9"] = "nine", ["10"] = "ten", ["11"] = "eleven", ["12"] = "twelve", ["20"] = "twenty",
        ["30"] = "thirty", ["100"] = "hundred", ["500"] = "five hundred",
    };

    private static readonly HashSet<string> SoftWords = ["please", "very", "so", "just", "really", "now", "okay", "ok", "oh", "um", "uh"];
    private static readonly HashSet<string> Articles = ["a", "an", "the"];
    private static readonly HashSet<string> Determiners =
        ["a", "an", "the", "my", "your", "his", "her", "its", "our", "their", "this", "that", "these", "those", "some", "any", "one", "every", "each", "no"];
    private static readonly HashSet<string> PastMarkers = ["yesterday", "ago", "last", "earlier", "previously"];
    private static readonly HashSet<string> FutureMarkers = ["tomorrow", "next", "tonight", "later", "soon"];
    private static readonly HashSet<string> PastForms =
    [
        "went", "came", "saw", "ate", "drank", "did", "was", "were", "had", "got", "took", "gave", "made", "said", "told",
        "wrote", "read", "bought", "brought", "thought", "found", "left", "met", "sat", "slept", "spoke", "stood",
        "understood", "woke", "won", "lost", "paid", "sent", "spent", "taught", "caught", "kept", "knew", "ran", "began",
        "broke", "chose", "forgot", "heard", "felt", "became", "built", "drove", "flew", "grew", "sang", "swam",
    ];
    private static readonly HashSet<string> ThirdPersonForms =
    [
        "goes", "comes", "does", "has", "gets", "makes", "takes", "plays", "works", "eats", "wants", "likes", "needs",
        "calls", "sends", "finishes", "meets", "gives", "helps",
    ];
    private static readonly HashSet<string> BaseVerbsAfterHeShe =
        ["do", "have", "go", "are", "am", "were", "like", "want", "need", "live", "work", "eat", "come", "play", "know"];
    private static readonly HashSet<string> Pronouns = ["i", "you", "he", "she", "it", "we", "they"];
    private static readonly HashSet<string> WhWords = ["what", "where", "when", "why", "how", "who", "which"];
    private static readonly HashSet<string> Modals = ["will", "can", "should", "must", "may", "could", "would"];

    [GeneratedRegex(@"[^a-z0-9'\s]")] private static partial Regex NonWord();
    [GeneratedRegex(@"\s+")] private static partial Regex Spaces();

    public static string Normalize(string input)
    {
        var s = NonWord().Replace(input.ToLowerInvariant().Replace('’', '\'').Replace('‘', '\''), " ");
        var words = new List<string>();
        foreach (var raw in Spaces().Split(s))
        {
            var w = raw.Trim('\'');
            if (w.Length == 0) continue;
            words.Add(Contractions.GetValueOrDefault(w) ?? Numbers.GetValueOrDefault(w) ?? w.Replace("'", ""));
        }
        return string.Join(' ', words);
    }

    public static List<string> Tokens(string s)
    {
        var n = Normalize(s);
        return n.Length == 0 ? [] : [.. n.Split(' ')];
    }

    private static double Distance(IReadOnlyList<string> a, IReadOnlyList<string> b)
    {
        static double Cost(string w) => SoftWords.Contains(w) ? 0.5 : 1;
        var dp = new double[a.Count + 1, b.Count + 1];
        for (var i = 1; i <= a.Count; i++) dp[i, 0] = dp[i - 1, 0] + Cost(a[i - 1]);
        for (var j = 1; j <= b.Count; j++) dp[0, j] = dp[0, j - 1] + Cost(b[j - 1]);
        for (var i = 1; i <= a.Count; i++)
        for (var j = 1; j <= b.Count; j++)
            dp[i, j] = Math.Min(Math.Min(dp[i - 1, j] + Cost(a[i - 1]), dp[i, j - 1] + Cost(b[j - 1])),
                dp[i - 1, j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1));
        return dp[a.Count, b.Count];
    }

    public static double Similarity(IReadOnlyList<string> a, IReadOnlyList<string> b)
    {
        var len = Math.Max(a.Count, b.Count);
        return len == 0 ? 1 : Math.Max(0, 1 - Distance(a, b) / len);
    }

    public static EvaluationResult Evaluate(string userAnswer, IReadOnlyList<string> accepted, string? expectedTense = null)
    {
        if (accepted.Count == 0) throw new ArgumentException("At least one accepted answer is required", nameof(accepted));
        var user = Tokens(userAnswer);
        var best = accepted[0];
        var bestTokens = Tokens(best);
        var bestSim = -1.0;
        foreach (var a in accepted)
        {
            var t = Tokens(a);
            var sim = Similarity(user, t);
            if (sim > bestSim) (bestSim, best, bestTokens) = (sim, a, t);
        }

        if (user.Count == 0)
            return new(Verdict.Incorrect, 0, userAnswer, accepted[0], [], bestTokens, []);

        var missing = bestTokens.Where(w => !user.Contains(w) && !SoftWords.Contains(w)).ToList();
        var extra = user.Where(w => !bestTokens.Contains(w) && !SoftWords.Contains(w)).ToList();

        if (bestSim >= 0.999 || (missing.Count == 0 && extra.Count == 0 && SameOrder(user, bestTokens)))
            return new(Verdict.Correct, 100, userAnswer, best, [], [], []);

        var issues = CheckGrammar(user, bestTokens, expectedTense);
        var score = Math.Clamp((int)Math.Round(bestSim * 100), 0, 99);
        var verdict = issues.Count == 0 && bestSim >= 0.8 ? Verdict.Acceptable : Verdict.Incorrect;
        return new(verdict, verdict == Verdict.Acceptable ? Math.Max(score, 85) : score, userAnswer,
            verdict == Verdict.Acceptable ? best : accepted[0], issues, missing, extra);
    }

    private static bool SameOrder(List<string> a, List<string> b) =>
        a.Where(w => !SoftWords.Contains(w)).SequenceEqual(b.Where(w => !SoftWords.Contains(w)));

    private static bool IsContinuous(List<string> t)
    {
        for (var i = 0; i < t.Count - 1; i++)
            if (t[i] is "am" or "is" or "are" && t[i + 1].EndsWith("ing")) return true;
        return false;
    }

    private static bool HasPastVerb(List<string> t) => t.Any(w => PastForms.Contains(w) || (w.Length > 4 && w.EndsWith("ed")));

    private static bool HasFutureForm(List<string> t)
    {
        var s = $" {string.Join(' ', t)} ";
        return s.Contains(" will ") || s.Contains(" shall ") || s.Contains(" going to ") || IsContinuous(t);
    }

    private static bool StartsWithVowelSound(string w)
    {
        string[] silentH = ["hour", "honest", "honour", "honor", "heir"];
        string[] consonantSound = ["uni", "use", "usu", "one", "once", "euro", "uk"];
        if (silentH.Any(w.StartsWith)) return true;
        if (consonantSound.Any(w.StartsWith)) return false;
        return "aeiou".Contains(w[0]);
    }

    public static List<GrammarIssue> CheckGrammar(List<string> user, List<string>? reference = null, string? expectedTense = null)
    {
        reference ??= [];
        var issues = new List<GrammarIssue>();
        var hasPastMarker = user.Any(PastMarkers.Contains) || reference.Any(PastMarkers.Contains);
        var hasFutureMarker = user.Any(FutureMarkers.Contains) && !hasPastMarker;

        // 1. Tense vs. time words
        var expectsPast = expectedTense == "simple_past" || (hasPastMarker && expectedTense is null);
        if ((hasPastMarker || expectedTense == "simple_past") && expectsPast)
        {
            if (IsContinuous(user) || user.Contains("will") || !HasPastVerb(user))
                issues.Add(new("tense", "Use the Simple Past tense",
                    "నిన్న / గతంలో జరిగిన పని కాబట్టి Past Simple Tense (V2: watched, went, saw) ఉపయోగించాలి."));
        }
        else if (hasFutureMarker || expectedTense == "simple_future")
        {
            if (!HasFutureForm(user) && HasPastVerb(user))
                issues.Add(new("tense", "Use the Future tense",
                    "రేపు / తర్వాత జరిగే పని కాబట్టి \"will + V1\" (Future Tense) ఉపయోగించాలి."));
        }

        // 2. Missing article
        for (var i = 0; i < reference.Count - 1; i++)
        {
            if (!Articles.Contains(reference[i])) continue;
            var noun = reference[i + 1];
            var idx = user.IndexOf(noun);
            if (idx < 0) continue;
            var prev = idx > 0 ? user[idx - 1] : "";
            if (!Determiners.Contains(prev))
            {
                issues.Add(new("article", $"Missing article: \"{reference[i]} {noun}\"",
                    $"\"{noun}\" ముందు \"{reference[i]}\" (article) చేర్చాలి. తెలుగులో articles ఉండవు, కానీ ఇంగ్లీష్‌లో ఒక్క వస్తువు గురించి చెప్పేటప్పుడు a / an / the తప్పనిసరి."));
                break;
            }
        }

        // 3. a / an
        for (var i = 0; i < user.Count - 1; i++)
        {
            var next = user[i + 1];
            if (user[i] == "a" && StartsWithVowelSound(next))
            {
                issues.Add(new("article", $"Use \"an\" before \"{next}\"", $"\"{next}\" అచ్చు శబ్దంతో మొదలవుతుంది కాబట్టి \"a\" కాదు, \"an\" వాడాలి."));
                break;
            }
            if (user[i] == "an" && !StartsWithVowelSound(next))
            {
                issues.Add(new("article", $"Use \"a\" before \"{next}\"", $"\"{next}\" హల్లు శబ్దంతో మొదలవుతుంది కాబట్టి \"an\" కాదు, \"a\" వాడాలి."));
                break;
            }
        }

        // 4. Subject–verb agreement
        for (var i = 0; i < user.Count - 1; i++)
        {
            var (s, v) = (user[i], user[i + 1]);
            if (s is "he" or "she" or "it" && BaseVerbsAfterHeShe.Contains(v))
            {
                var fix = v switch { "do" => "does", "have" => "has", "go" => "goes", "are" or "am" => "is", "were" => "was", _ => v + "s" };
                issues.Add(new("agreement", $"\"{s} {v}\" → \"{s} {fix}\"", $"He / She / It తో క్రియ మారుతుంది: \"{s} {fix}\" అనాలి."));
                break;
            }
            if ((s is "i" or "you" or "we" or "they" && v is "does" or "has" or "is") ||
                (s is "you" or "we" or "they" && v == "was") || (s == "i" && v == "are"))
            {
                var fix = v switch { "does" => "do", "has" => "have", "was" => "were", "is" or "are" => s == "i" ? "am" : "are", _ => v };
                issues.Add(new("agreement", $"\"{s} {v}\" → \"{s} {fix}\"", $"\"{s}\" తో \"{fix}\" వాడాలి, \"{v}\" కాదు."));
                break;
            }
        }

        // 5. did / modal + wrong verb form
        for (var i = 0; i < user.Count - 1; i++)
        {
            var aux = user[i];
            var j = i + 1;
            if (j < user.Count && user[j] == "not") j++;
            if (j < user.Count && Pronouns.Contains(user[j])) j++;
            if (j >= user.Count) continue;
            var v = user[j];
            if (aux == "did" && (PastForms.Contains(v) || (v.Length > 4 && v.EndsWith("ed"))))
            {
                issues.Add(new("verbForm", "After \"did\" use the base verb", $"\"did\" తర్వాత ఎప్పుడూ V1 (మూల క్రియ) రావాలి — \"{v}\" కాదు."));
                break;
            }
            if (Modals.Contains(aux) && ((PastForms.Contains(v) && v != "read") || ThirdPersonForms.Contains(v) || v == "to"))
            {
                issues.Add(new("verbForm", $"After \"{aux}\" use the base verb", $"\"{aux}\" తర్వాత V1 మాత్రమే వస్తుంది (to, s/es, V2 రావు)."));
                break;
            }
        }

        // 6. Question word order
        if (user.Count >= 3 && WhWords.Contains(user[0]) && Pronouns.Contains(user[1]))
            issues.Add(new("wordOrder", "Question word order",
                "ప్రశ్నలో సహాయక క్రియ (is / are / do / did) subject ముందుకు రావాలి: \"Where are you going?\""));

        return issues;
    }
}
