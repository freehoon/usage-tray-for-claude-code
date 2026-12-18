using System.Windows;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Animation;
using ClaudeUsageTray.Infrastructure;
using ClaudeUsageTray.Tray;

namespace ClaudeUsageTray.Views;

/// <summary>
/// The panel that slides out of the taskbar corner when the tray icon is clicked (FR-06,
/// docs/02-design.md §5.2).
/// </summary>
public partial class FlyoutWindow : Window
{
    private static readonly Duration ShowDuration = TimeSpan.FromMilliseconds(260);
    private static readonly Duration FadeInDuration = TimeSpan.FromMilliseconds(160);
    private static readonly Duration HideDuration = TimeSpan.FromMilliseconds(160);

    private TaskbarEdge _edge = TaskbarEdge.Bottom;
    private FlyoutAnchor? _anchor;
    private bool _hiding;

    public FlyoutWindow()
    {
        InitializeComponent();
        SourceInitialized += (_, _) => NativeMethods.MakeToolWindow(this);
        Deactivated += (_, _) => HideAnimated();
        // Content can change size while open (loading → data, error text); stay glued to the corner.
        SizeChanged += (_, _) => PlaceAtAnchor();
        PreviewKeyDown += (_, e) =>
        {
            if (e.Key == Key.Escape) HideAnimated();
        };
    }

    public event EventHandler? OpenMainRequested;

    /// <summary>When the flyout last started hiding (UTC). Used to ignore the tray click that caused it.</summary>
    public DateTime LastHiddenAtUtc { get; private set; } = DateTime.MinValue;

    public bool IsShownOrShowing => IsVisible && !_hiding;

    public void ShowAnimated()
    {
        _hiding = false;

        // Show off-screen first so WPF measures the real size, then place it in the corner.
        _anchor = null;
        Root.Opacity = 0;
        Left = -32000;
        Top = -32000;
        Show();
        UpdateLayout();

        var anchor = FlyoutPositioner.Compute();
        _anchor = anchor;
        _edge = anchor.Edge;
        PlaceAtAnchor();

        Activate();
        Focus();
        AnimateIn();
    }

    public void HideAnimated()
    {
        if (_hiding || !IsVisible) return;
        _hiding = true;
        LastHiddenAtUtc = DateTime.UtcNow;

        var (property, distance) = SlideAxis();
        var slide = new DoubleAnimation(0, distance * 0.6, HideDuration)
        {
            EasingFunction = new CubicEase { EasingMode = EasingMode.EaseIn },
        };
        var fade = new DoubleAnimation(Root.Opacity, 0, HideDuration);
        slide.Completed += (_, _) =>
        {
            if (!_hiding) return; // re-opened during the animation
            Hide();
            Slide.BeginAnimation(property, null);
            Root.BeginAnimation(OpacityProperty, null);
            Slide.X = 0;
            Slide.Y = 0;
            _hiding = false;
        };
        Slide.BeginAnimation(property, slide);
        Root.BeginAnimation(OpacityProperty, fade);
    }

    private void PlaceAtAnchor()
    {
        if (_anchor is not { } anchor || !IsVisible) return;
        var (left, top) = anchor.Place(ActualWidth, ActualHeight);
        Left = left;
        Top = top;
    }

    private void AnimateIn()
    {
        Slide.BeginAnimation(TranslateTransform.XProperty, null);
        Slide.BeginAnimation(TranslateTransform.YProperty, null);
        Slide.X = 0;
        Slide.Y = 0;

        var (property, distance) = SlideAxis();
        var slide = new DoubleAnimation(distance, 0, ShowDuration)
        {
            EasingFunction = new CubicEase { EasingMode = EasingMode.EaseOut },
        };
        var fade = new DoubleAnimation(0, 1, FadeInDuration);
        Slide.BeginAnimation(property, slide);
        Root.BeginAnimation(OpacityProperty, fade);
    }

    /// <summary>Slide from the taskbar side by the panel's own size (plus the margin).</summary>
    private (DependencyProperty Property, double Distance) SlideAxis() => _edge switch
    {
        TaskbarEdge.Top => (TranslateTransform.YProperty, -(Root.ActualHeight + 12)),
        TaskbarEdge.Left => (TranslateTransform.XProperty, -(Root.ActualWidth + 12)),
        TaskbarEdge.Right => (TranslateTransform.XProperty, Root.ActualWidth + 12),
        _ => (TranslateTransform.YProperty, Root.ActualHeight + 12),
    };

    private void OpenMain_Click(object sender, RoutedEventArgs e)
    {
        HideAnimated();
        OpenMainRequested?.Invoke(this, EventArgs.Empty);
    }

    /// <summary>Detach the visual content for off-screen rendering (--snapshot).</summary>
    internal FrameworkElement DetachContentForSnapshot()
    {
        var content = (FrameworkElement)Content;
        Content = null;
        content.ClearValue(RenderTransformProperty);
        return content;
    }
}
