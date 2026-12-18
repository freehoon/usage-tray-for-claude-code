using System.ComponentModel;
using System.Diagnostics;
using ClaudeUsageTray.Core.Credentials;
using ClaudeUsageTray.Infrastructure;

namespace ClaudeUsageTray.Services;

/// <summary>
/// Runs the Claude Code CLI without a window so that it renews its own login (FR-17, docs/02-design.md §3.4).
/// The process is never killed, not even on timeout or when this app exits: stopping it between
/// receiving a new token and saving it would sign the user out of Claude Code.
/// </summary>
internal sealed class ClaudeCodeRunner
{
    private static readonly TimeSpan MaxWait = TimeSpan.FromSeconds(60);

    private Process? _process;

    public async Task<CliRunResult> RunAsync(CancellationToken cancellationToken)
    {
        if (_process is { HasExited: false }) return CliRunResult.StillRunning;

        var exe = ClaudeCodeCli.Find();
        if (exe is null)
        {
            Log.Info("Claude Code run: NotFound");
            return CliRunResult.NotFound;
        }

        var stopwatch = Stopwatch.StartNew();
        try
        {
            _process?.Dispose();
            _process = Start(exe);
        }
        catch (Exception ex) when (ex is Win32Exception or InvalidOperationException or IOException)
        {
            _process = null;
            Log.Warn($"Claude Code run: StartFailed ({ex.GetType().Name})");
            return CliRunResult.StartFailed;
        }

        using var timeout = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
        timeout.CancelAfter(MaxWait);
        try
        {
            await _process.WaitForExitAsync(timeout.Token);
        }
        catch (OperationCanceledException) when (!cancellationToken.IsCancellationRequested)
        {
            Log.Warn($"Claude Code run: StillRunning after {stopwatch.Elapsed.TotalSeconds:0} s");
            return CliRunResult.StillRunning;
        }

        Log.Info($"Claude Code run: Completed (exit={_process.ExitCode}, {stopwatch.Elapsed.TotalSeconds:0.0} s)");
        return CliRunResult.Completed;
    }

    private static Process Start(string exe)
    {
        Directory.CreateDirectory(AppPaths.LocalDir);
        var info = new ProcessStartInfo(exe)
        {
            UseShellExecute = false,
            CreateNoWindow = true,
            WorkingDirectory = AppPaths.LocalDir,
            RedirectStandardInput = true,
            RedirectStandardOutput = true,
            RedirectStandardError = true,
        };
        foreach (var argument in ClaudeCodeCli.RenewArguments) info.ArgumentList.Add(argument);
        foreach (var name in ClaudeCodeCli.IgnoredEnvVars) info.Environment.Remove(name);

        var process = Process.Start(info) ?? throw new InvalidOperationException("No process started");
        process.StandardInput.Close(); // otherwise it waits for piped input
        // Drain without keeping anything: the output holds account details and isn't needed.
        process.BeginOutputReadLine();
        process.BeginErrorReadLine();
        return process;
    }
}
