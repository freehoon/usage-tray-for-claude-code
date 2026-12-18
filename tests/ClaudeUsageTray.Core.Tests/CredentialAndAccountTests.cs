using ClaudeUsageTray.Core.Account;
using ClaudeUsageTray.Core.Credentials;

namespace ClaudeUsageTray.Core.Tests;

public class CredentialAndAccountTests
{
    [Fact]
    public void Reads_oauth_entry_and_ignores_mcp_entries()
    {
        var result = CredentialReader.Read(TestData.FixturePath("credentials-valid.json"));

        Assert.Equal(CredentialStatus.Ok, result.Status);
        Assert.Equal("fake-access-token-not-real", result.Credentials!.AccessToken);
        Assert.Equal("pro", result.Credentials.SubscriptionType);
        Assert.Equal(DateTimeOffset.FromUnixTimeMilliseconds(1796281772770), result.Credentials.ExpiresAt);
    }

    [Fact] // NFR-01: the token must never appear in ToString output (logs, exceptions, debugger)
    public void ToString_never_contains_the_token()
    {
        var result = CredentialReader.Read(TestData.FixturePath("credentials-valid.json"));

        Assert.DoesNotContain("fake-access-token", result.Credentials!.ToString());
        Assert.DoesNotContain("fake-access-token", result.ToString());
        Assert.Contains("<redacted>", result.Credentials.ToString());
    }

    [Fact] // FR-09 / FR-12
    public void Missing_file_and_missing_entry_are_reported_separately()
    {
        Assert.Equal(CredentialStatus.FileNotFound, CredentialReader.Read(Path.Combine(Path.GetTempPath(), Guid.NewGuid() + ".json")).Status);
        Assert.Equal(CredentialStatus.NoOAuthEntry, CredentialReader.Read(TestData.FixturePath("credentials-no-oauth.json")).Status);
    }

    [Fact]
    public void Malformed_json_does_not_leak_content_in_error()
    {
        var result = CredentialReader.Parse("{ \"claudeAiOauth\": { \"accessToken\": \"secret-value\" ");
        Assert.Equal(CredentialStatus.Unreadable, result.Status);
        Assert.DoesNotContain("secret-value", result.Error ?? "");
    }

    [Fact]
    public void Expiry_uses_a_safety_margin()
    {
        var now = DateTimeOffset.UtcNow;
        Assert.True(new OAuthCredentials("t", now.AddSeconds(10), null, null).IsExpired(now));
        Assert.False(new OAuthCredentials("t", now.AddMinutes(10), null, null).IsExpired(now));
        Assert.False(new OAuthCredentials("t", null, null, null).IsExpired(now));
    }

    [Fact] // .claude.json may contain duplicate keys; we only need oauthAccount
    public void Reads_account_from_global_config()
    {
        var account = AccountReader.Read(TestData.FixturePath("claude-global.json"));

        Assert.NotNull(account);
        Assert.Equal("Sample User", account!.DisplayName);
        Assert.Equal("user@example.com", account.Email);
        Assert.Equal("Example Org", account.OrganizationName);
    }

    [Fact]
    public void Account_is_null_when_missing()
    {
        Assert.Null(AccountReader.Parse("{\"numStartups\":1}"));
        Assert.Null(AccountReader.Read(Path.Combine(Path.GetTempPath(), Guid.NewGuid() + ".json")));
    }

    [Theory]
    [InlineData("pro", null, "Pro")]
    [InlineData("max", "default_claude_max_20x", "Max 20x")]
    [InlineData("max", "default_claude_max_5x", "Max 5x")]
    [InlineData("team", null, "Team")]
    [InlineData("custom", null, "Custom")]
    [InlineData(null, null, null)]
    public void Plan_names(string? subscription, string? tier, string? expected) =>
        Assert.Equal(expected, PlanFormatter.Format(subscription, tier));

    [Theory]
    [InlineData("someone@gmail.com", "s***@gmail.com")]
    [InlineData("x@y.z", "x***@y.z")]
    [InlineData("nope", "***")]
    public void Email_masking(string email, string expected) => Assert.Equal(expected, AccountInfo.MaskEmail(email));

    [Theory] // reports must not carry full e-mails, even inside organisation names
    [InlineData("someone@gmail.com's Organization", "s***@gmail.com's Organization")]
    [InlineData("Example Org", "Example Org")]
    [InlineData("a@b.co and c@d.io", "a***@b.co and c***@d.io")]
    public void Emails_inside_text_are_masked(string text, string expected) =>
        Assert.Equal(expected, AccountInfo.MaskEmailsIn(text));
}
