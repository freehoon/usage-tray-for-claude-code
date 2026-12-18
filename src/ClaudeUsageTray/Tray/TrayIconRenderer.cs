using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;

namespace ClaudeUsageTray.Tray;

/// <summary>
/// Draws the tray icon: grey ring + arc for the 5-hour usage (docs/02-design.md §5.4).
/// Returns an HICON the caller must free with DestroyIcon.
/// </summary>
internal static class TrayIconRenderer
{
    private static readonly Color Track = Color.FromArgb(150, 128, 128, 128);
    private static readonly Color Normal = Color.FromArgb(255, 0x2B, 0x8A, 0xF0);
    private static readonly Color Critical = Color.FromArgb(255, 0xE5, 0x53, 0x4B);
    private static readonly Color Dim = Color.FromArgb(255, 0x8A, 0x8A, 0x8A);

    public static IntPtr Render(int size, double? percent, bool critical, bool dim)
    {
        using var bitmap = new Bitmap(size, size, PixelFormat.Format32bppArgb);
        using (var g = Graphics.FromImage(bitmap))
        {
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            g.Clear(Color.Transparent);

            var stroke = Math.Max(2f, size / 6.5f);
            var inset = stroke / 2f + 0.5f;
            var rect = new RectangleF(inset, inset, size - 2 * inset, size - 2 * inset);

            using (var trackPen = new Pen(Track, stroke))
                g.DrawEllipse(trackPen, rect);

            if (percent is { } p && p > 0)
            {
                var color = dim ? Dim : critical ? Critical : Normal;
                var sweep = (float)(360.0 * Math.Clamp(p, 0, 100) / 100.0);
                using var arcPen = new Pen(color, stroke) { StartCap = LineCap.Round, EndCap = LineCap.Round };
                if (sweep >= 359.5f) g.DrawEllipse(arcPen, rect);
                else g.DrawArc(arcPen, rect, -90f, Math.Max(sweep, 8f));
            }

            // Small centre dot so the icon is recognisable even at 0%.
            var dot = Math.Max(2f, size / 6f);
            using var dotBrush = new SolidBrush(dim || percent is null ? Dim : Normal);
            g.FillEllipse(dotBrush, (size - dot) / 2f, (size - dot) / 2f, dot, dot);
        }
        return bitmap.GetHicon();
    }
}
