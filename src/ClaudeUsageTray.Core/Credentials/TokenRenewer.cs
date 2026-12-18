namespace ClaudeUsageTray.Core.Credentials;

/// <summary>What happened to the Claude Code process.</summary>
public enum CliRunResult
{
    Completed,
    NotFound,
    StartFailed,
    StillRunning,
}

public enum RenewalOutcome
{
    /// <summary>The stored login is valid again.</summary>
    Renewed,

    /// <summary>Claude Code ran, but the stored login is still expired.</summary>
    NotRenewed,

    CliNotFound,
    StartFailed,

    /// <summary>Claude Code has not finished yet. It is never killed: that could cost the user their login.</summary>
    StillRunning,

    /// <summary>A recent attempt failed; waiting before the next one.</summary>
    Waiting,
}

/// <summary>
/// Gets an expired login renewed by running Claude Code, which renews its own token (FR-17, ADR-014).
/// This class never sees a token: it starts the run, then asks <c>isValid</c> whether it helped.
/// </summary>
public sealed class TokenRenewer
{
    private static readonly TimeSpan MaxWait = TimeSpan.FromMinutes(30);

    private readonly Func<CancellationToken, Task<CliRunResult>> _runClaudeCode;
    private readonly TimeProvider _time;
    private DateTimeOffset _notBefore = DateTimeOffset.MinValue;
    private int _failures;

    public TokenRenewer(Func<CancellationToken, Task<CliRunResult>> runClaudeCode, TimeProvider? time = null)
    {
        _runClaudeCode = runClaudeCode;
        _time = time ?? TimeProvider.System;
    }

    /// <param name="isValid">Re-reads the stored login; true when it is no longer expired.</param>
    /// <param name="userRequested">The user pressed refresh: don't wait out the retry delay.</param>
    public async Task<RenewalOutcome> RenewAsync(Func<bool> isValid, bool userRequested, CancellationToken cancellationToken)
    {
        if (!userRequested && _time.GetUtcNow() < _notBefore) return RenewalOutcome.Waiting;

        var run = await _runClaudeCode(cancellationToken);
        if (isValid())
        {
            _failures = 0;
            _notBefore = DateTimeOffset.MinValue;
            return RenewalOutcome.Renewed;
        }

        _failures++;
        _notBefore = _time.GetUtcNow() + RetryDelay(_failures);
        return run switch
        {
            CliRunResult.NotFound => RenewalOutcome.CliNotFound,
            CliRunResult.StartFailed => RenewalOutcome.StartFailed,
            CliRunResult.StillRunning => RenewalOutcome.StillRunning,
            _ => RenewalOutcome.NotRenewed,
        };
    }

    /// <summary>2, 4, 8, 16, then 30 minutes.</summary>
    public static TimeSpan RetryDelay(int failures)
    {
        var delay = TimeSpan.FromMinutes(Math.Pow(2, Math.Clamp(failures, 1, 5)));
        return delay > MaxWait ? MaxWait : delay;
    }
}
