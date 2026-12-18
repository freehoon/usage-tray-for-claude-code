namespace ClaudeUsageTray.Infrastructure;

/// <summary>
/// FR-13: one instance per user session. A second launch signals the first one to show its
/// main window and then exits.
/// </summary>
internal sealed class SingleInstance : IDisposable
{
    private readonly Mutex _mutex;
    private readonly EventWaitHandle _showEvent;
    private RegisteredWaitHandle? _registration;
    private bool _owned;

    public SingleInstance(string name)
    {
        _mutex = new Mutex(false, $@"Local\{name}.Mutex");
        _showEvent = new EventWaitHandle(false, EventResetMode.AutoReset, $@"Local\{name}.Show");
    }

    /// <summary>Raised on a thread-pool thread.</summary>
    public event Action? ShowRequested;

    public bool TryAcquire()
    {
        try
        {
            _owned = _mutex.WaitOne(0);
        }
        catch (AbandonedMutexException)
        {
            _owned = true; // previous instance crashed; we own it now
        }

        if (_owned)
        {
            _registration = ThreadPool.RegisterWaitForSingleObject(
                _showEvent, (_, _) => ShowRequested?.Invoke(), null, Timeout.Infinite, executeOnlyOnce: false);
        }
        return _owned;
    }

    public void SignalFirstInstance()
    {
        NativeMethods.AllowSetForegroundWindow(NativeMethods.ASFW_ANY);
        _showEvent.Set();
    }

    public void Dispose()
    {
        _registration?.Unregister(null);
        if (_owned)
        {
            try { _mutex.ReleaseMutex(); } catch (ApplicationException) { }
        }
        _mutex.Dispose();
        _showEvent.Dispose();
    }
}
