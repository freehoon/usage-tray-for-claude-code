using ClaudeUsageTray.Infrastructure;
using Forms = System.Windows.Forms;

namespace ClaudeUsageTray.Tray;

/// <summary>
/// The work-area corner next to the notification area, in DIPs. The flyout keeps this anchor
/// while open, so when its content grows (e.g. data arrives after "loading") it grows away
/// from the taskbar instead of over it.
/// </summary>
internal readonly record struct FlyoutAnchor(TaskbarEdge Edge, double WorkLeft, double WorkTop, double WorkRight, double WorkBottom)
{
    public (double Left, double Top) Place(double widthDip, double heightDip) => Edge switch
    {
        TaskbarEdge.Top => (WorkRight - widthDip, WorkTop),
        TaskbarEdge.Left => (WorkLeft, WorkBottom - heightDip),
        _ => (WorkRight - widthDip, WorkBottom - heightDip), // Bottom, Right
    };
}

/// <summary>
/// Screen coordinates are in system-DPI pixels (ADR-004), so DIP = pixels / SystemDpiScale.
/// </summary>
internal static class FlyoutPositioner
{
    public static FlyoutAnchor Compute()
    {
        var scale = NativeMethods.SystemDpiScale;
        var screen = Forms.Screen.FromPoint(Forms.Control.MousePosition);
        var work = screen.WorkingArea;
        var bounds = screen.Bounds;

        var edge = TaskbarEdge.Bottom;
        double left = work.Left, top = work.Top, right = work.Right, bottom = work.Bottom;

        if (NativeMethods.GetTaskbar() is { } taskbar && Intersects(taskbar.Rect, bounds))
        {
            edge = taskbar.Edge;

            // With an auto-hide taskbar the working area is the whole screen; keep clear of the bar anyway.
            if (taskbar.AutoHide || work == bounds)
            {
                var r = taskbar.Rect;
                switch (edge)
                {
                    case TaskbarEdge.Bottom: bottom = Math.Min(bottom, r.Top); break;
                    case TaskbarEdge.Top: top = Math.Max(top, r.Bottom); break;
                    case TaskbarEdge.Left: left = Math.Max(left, r.Right); break;
                    case TaskbarEdge.Right: right = Math.Min(right, r.Left); break;
                }
            }
        }

        return new FlyoutAnchor(edge, left / scale, top / scale, right / scale, bottom / scale);
    }

    private static bool Intersects(NativeMethods.RECT r, System.Drawing.Rectangle b) =>
        r.Left < b.Right && r.Right > b.Left && r.Top < b.Bottom && r.Bottom > b.Top;
}
