using System.ComponentModel;
using System.Windows;
using ClaudeUsageTray.Infrastructure;

namespace ClaudeUsageTray.Views;

/// <summary>The "확인창" shown on manual launch. Closing hides it to the tray (FR-08).</summary>
public partial class MainWindow : Window
{
    public MainWindow()
    {
        InitializeComponent();
        SourceInitialized += (_, _) => NativeMethods.UseDarkTitleBar(this);
    }

    /// <summary>Set by App when the user really wants to exit.</summary>
    internal bool AllowClose { get; set; }

    /// <summary>Raised when the window is hidden instead of closed.</summary>
    internal event EventHandler? HiddenToTray;

    protected override void OnClosing(CancelEventArgs e)
    {
        if (!AllowClose)
        {
            e.Cancel = true;
            Hide();
            HiddenToTray?.Invoke(this, EventArgs.Empty);
        }
        base.OnClosing(e);
    }

    public void BringToFront()
    {
        if (!IsVisible) Show();
        if (WindowState == WindowState.Minimized) WindowState = WindowState.Normal;
        Activate();
        Topmost = true;  // reliable way to come to the front from the tray
        Topmost = false;
        Focus();
    }

    /// <summary>Detach the visual content for off-screen rendering (--snapshot).</summary>
    internal FrameworkElement DetachContentForSnapshot()
    {
        var content = (FrameworkElement)Content;
        Content = null;
        content.Width = Width - 16; // client width without the window frame
        return content;
    }
}
