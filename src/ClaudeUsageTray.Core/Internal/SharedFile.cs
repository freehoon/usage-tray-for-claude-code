using System.Text;

namespace ClaudeUsageTray.Core.Internal;

internal static class SharedFile
{
    /// <summary>
    /// Reads a file that another process (Claude Code) may be writing at the same time.
    /// Opens with full sharing so we never block the writer, and retries briefly on transient IO errors.
    /// </summary>
    public static string ReadAllText(string path)
    {
        for (var attempt = 0; ; attempt++)
        {
            try
            {
                using var fs = new FileStream(path, FileMode.Open, FileAccess.Read,
                    FileShare.ReadWrite | FileShare.Delete);
                using var reader = new StreamReader(fs, Encoding.UTF8, detectEncodingFromByteOrderMarks: true);
                return reader.ReadToEnd();
            }
            catch (IOException) when (attempt < 2 && File.Exists(path))
            {
                Thread.Sleep(120);
            }
        }
    }
}
