using System.Text;

namespace ClaudeUsageTray.Infrastructure;

/// <summary>
/// Minimal file logger. NFR-01: never pass tokens or file contents to it — only statuses,
/// HTTP codes and exception type names.
/// </summary>
internal static class Log
{
    private const long MaxBytes = 1024 * 1024;
    private static readonly object Gate = new();
    private static string? _file;

    public static void Init()
    {
        try
        {
            Directory.CreateDirectory(AppPaths.LogDir);
            _file = Path.Combine(AppPaths.LogDir, "app.log");
        }
        catch
        {
            _file = null;
        }
    }

    public static void Info(string message) => Write("INFO", message);
    public static void Warn(string message) => Write("WARN", message);

    public static void Error(string message, Exception? ex = null) =>
        Write("ERROR", ex is null ? message : $"{message} | {ex.GetType().Name}: {ex.Message}\n{ex.StackTrace}");

    private static void Write(string level, string message)
    {
        var file = _file;
        if (file is null) return;
        try
        {
            lock (Gate)
            {
                var info = new FileInfo(file);
                if (info.Exists && info.Length > MaxBytes)
                {
                    var old = Path.Combine(AppPaths.LogDir, "app.1.log");
                    File.Move(file, old, overwrite: true);
                }
                File.AppendAllText(file, $"{DateTimeOffset.Now:yyyy-MM-dd HH:mm:ss.fff zzz} [{level}] {message}{Environment.NewLine}", Encoding.UTF8);
            }
        }
        catch
        {
            // Logging must never take the app down.
        }
    }
}
