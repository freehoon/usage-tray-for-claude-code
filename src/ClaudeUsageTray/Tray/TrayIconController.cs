using System.ComponentModel;
using ClaudeUsageTray.Core;
using ClaudeUsageTray.Infrastructure;
using ClaudeUsageTray.ViewModels;
using ClaudeUsageTray.Views;
using Drawing = System.Drawing;
using Forms = System.Windows.Forms;

namespace ClaudeUsageTray.Tray;

/// <summary>Tray icon, its menu and the flyout toggle (FR-05, FR-06, FR-07).</summary>
internal sealed class TrayIconController : IDisposable
{
    private static readonly TimeSpan ReopenGuard = TimeSpan.FromMilliseconds(350);

    private readonly MainViewModel _vm;
    private readonly FlyoutWindow _flyout;
    private readonly Forms.NotifyIcon _icon;
    private readonly Forms.ToolStripMenuItem _autoStartItem;
    private readonly Action _showMain;
    private readonly Action _exit;
    private IntPtr _hIcon;
    private bool _disposed;

    public TrayIconController(MainViewModel vm, FlyoutWindow flyout, Action showMain, Action refresh, Action exit)
    {
        _vm = vm;
        _flyout = flyout;
        _showMain = showMain;
        _exit = exit;

        var menu = BuildMenu(_showMain, refresh, () => _vm.AutoStartEnabled = !_vm.AutoStartEnabled, _exit, out _autoStartItem);
        menu.Opening += (_, _) =>
        {
            _vm.RefreshAutoStartFromSystem();
            _autoStartItem.Checked = _vm.AutoStartEnabled;
        };

        _icon = new Forms.NotifyIcon
        {
            Text = "Usage Tray",
            ContextMenuStrip = menu,
            Visible = false,
        };
        _icon.MouseClick += OnMouseClick;

        _flyout.OpenMainRequested += (_, _) => _showMain();
        _vm.PropertyChanged += OnViewModelChanged;

        UpdateIcon();
        _icon.Visible = true;
    }

    /// <summary>
    /// The right-click menu (FR-07, docs/02-design.md §5.5). Also used by --snapshot --target traymenu.
    /// </summary>
    internal static Forms.ContextMenuStrip BuildMenu(Action showMain, Action refresh, Action toggleAutoStart, Action exit,
        out Forms.ToolStripMenuItem autoStartItem)
    {
        autoStartItem = new Forms.ToolStripMenuItem("Windows 시작 시 자동 실행");
        autoStartItem.Click += (_, _) => toggleAutoStart();

        var menu = new Forms.ContextMenuStrip
        {
            Renderer = new DarkMenuRenderer(),
            ShowImageMargin = false,
            ShowCheckMargin = true,
            Font = new Drawing.Font("Segoe UI", 9f),
        };
        menu.Items.Add("사용량 창 열기", null, (_, _) => showMain());
        menu.Items.Add("지금 새로고침", null, (_, _) => refresh());
        menu.Items.Add(new Forms.ToolStripSeparator());
        menu.Items.Add(autoStartItem);
        menu.Items.Add(new Forms.ToolStripSeparator());
        menu.Items.Add("종료", null, (_, _) => exit());
        return menu;
    }

    /// <summary>Raised when the flyout opens (the monitor refreshes stale data).</summary>
    public event EventHandler? FlyoutOpened;

    public void ShowFlyout()
    {
        _vm.Reapply(); // refresh "Resets at …" texts relative to now
        _flyout.ShowAnimated();
        FlyoutOpened?.Invoke(this, EventArgs.Empty);
    }

    public void ShowBalloon(string title, string text)
    {
        _icon.BalloonTipTitle = title;
        _icon.BalloonTipText = text;
        _icon.ShowBalloonTip(4000);
    }

    private void OnMouseClick(object? sender, Forms.MouseEventArgs e)
    {
        if (e.Button != Forms.MouseButtons.Left) return;

        if (_flyout.IsShownOrShowing)
        {
            _flyout.HideAnimated();
            return;
        }

        // Clicking the icon deactivates an open flyout first; don't immediately reopen it.
        if (DateTime.UtcNow - _flyout.LastHiddenAtUtc < ReopenGuard) return;

        ShowFlyout();
    }

    private void OnViewModelChanged(object? sender, PropertyChangedEventArgs e)
    {
        if (e.PropertyName is nameof(MainViewModel.State) or nameof(MainViewModel.TrayTooltip))
            UpdateIcon();
    }

    private void UpdateIcon()
    {
        if (_disposed) return;

        var state = _vm.State;
        var session = _vm.SessionLimit;
        var dim = state.IsStale || state.Status is not (UsageStatus.Ok or UsageStatus.Loading);
        var size = Math.Max(16, Forms.SystemInformation.SmallIconSize.Width);

        var newHandle = TrayIconRenderer.Render(size, session?.PercentPrecise, session?.IsCritical ?? false, dim);
        var oldHandle = _hIcon;
        _icon.Icon = Drawing.Icon.FromHandle(newHandle);
        _hIcon = newHandle;
        if (oldHandle != IntPtr.Zero) NativeMethods.DestroyIcon(oldHandle);

        _icon.Text = _vm.TrayTooltip;
    }

    public void Dispose()
    {
        if (_disposed) return;
        _disposed = true;
        _vm.PropertyChanged -= OnViewModelChanged;
        _icon.Visible = false;
        _icon.ContextMenuStrip?.Dispose();
        _icon.Dispose();
        if (_hIcon != IntPtr.Zero) NativeMethods.DestroyIcon(_hIcon);
        _hIcon = IntPtr.Zero;
    }
}

/// <summary>Dark context menu to match the flyout (docs/02-design.md §5.5).</summary>
internal sealed class DarkMenuRenderer : Forms.ToolStripProfessionalRenderer
{
    private static readonly Drawing.Color Text = Drawing.Color.FromArgb(0xE6, 0xE6, 0xE6);
    private static readonly Drawing.Color SelectedText = Drawing.Color.White;
    private static readonly Drawing.Color SelectedBack = Drawing.Color.FromArgb(0x00, 0x78, 0xD4); // = usage bar
    private static readonly Drawing.Color DisabledSelectedBack = Drawing.Color.FromArgb(0x33, 0x33, 0x33);

    public DarkMenuRenderer() : base(new DarkColors()) { RoundedEdges = false; }

    protected override void OnRenderMenuItemBackground(Forms.ToolStripItemRenderEventArgs e)
    {
        // Paint the highlight ourselves. In a WPF host WinForms visual styles are off, and then the
        // base renderer ignores the colour table and fills with the light system highlight, which
        // left our light text unreadable (b2 user check).
        if (!e.Item.Selected) return;
        var scale = e.Graphics.DpiX / 96f;
        var bounds = Drawing.Rectangle.FromLTRB(
            (int)Math.Round(2 * scale), 0, e.Item.Width - (int)Math.Round(scale), e.Item.Height);
        using var brush = new Drawing.SolidBrush(e.Item.Enabled ? SelectedBack : DisabledSelectedBack);
        e.Graphics.FillRectangle(brush, bounds);
    }

    protected override void OnRenderItemText(Forms.ToolStripItemTextRenderEventArgs e)
    {
        e.TextColor = !e.Item.Enabled ? Drawing.Color.Gray : e.Item.Selected ? SelectedText : Text;
        base.OnRenderItemText(e);
    }

    protected override void OnRenderItemCheck(Forms.ToolStripItemImageRenderEventArgs e)
    {
        var r = e.ImageRectangle;
        using var pen = new Drawing.Pen(e.Item.Selected ? SelectedText : Text, 1.6f);
        e.Graphics.SmoothingMode = Drawing.Drawing2D.SmoothingMode.AntiAlias;
        var x = r.Left + r.Width * 0.22f;
        var y = r.Top + r.Height * 0.52f;
        e.Graphics.DrawLines(pen, new[]
        {
            new Drawing.PointF(x, y),
            new Drawing.PointF(x + r.Width * 0.2f, y + r.Height * 0.2f),
            new Drawing.PointF(x + r.Width * 0.56f, y - r.Height * 0.24f),
        });
    }

    private sealed class DarkColors : Forms.ProfessionalColorTable
    {
        private static readonly Drawing.Color Bg = Drawing.Color.FromArgb(0x20, 0x20, 0x20);
        private static readonly Drawing.Color Hover = Drawing.Color.FromArgb(0x33, 0x33, 0x33);
        private static readonly Drawing.Color Border = Drawing.Color.FromArgb(0x3A, 0x3A, 0x3A);

        public override Drawing.Color ToolStripDropDownBackground => Bg;
        public override Drawing.Color MenuBorder => Border;
        public override Drawing.Color MenuItemBorder => Hover;
        public override Drawing.Color MenuItemSelected => Hover;
        public override Drawing.Color ImageMarginGradientBegin => Bg;
        public override Drawing.Color ImageMarginGradientMiddle => Bg;
        public override Drawing.Color ImageMarginGradientEnd => Bg;
        public override Drawing.Color SeparatorDark => Border;
        public override Drawing.Color SeparatorLight => Bg;
        public override Drawing.Color CheckBackground => Bg;
        public override Drawing.Color CheckSelectedBackground => Hover;
        public override Drawing.Color CheckPressedBackground => Hover;
    }
}
