using System;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Threading;

namespace CodexWeekly
{
    // All state transitions and view updates run on the UI dispatcher. File and RPC reads do not.
    internal sealed class UsageMonitor : IDisposable
    {
        private Sessions sessions;
        private readonly CancellationTokenSource lifetime = new CancellationTokenSource();
        internal static readonly TimeSpan RefreshInterval = TimeSpan.FromSeconds(30);
        private readonly DispatcherTimer timer = new DispatcherTimer { Interval = RefreshInterval };
        private readonly Action<Quota, DateTimeOffset, bool, string, bool> render;
        private Quota current;
        internal Quota Current { get { return current; } }
        private DateTimeOffset nextSync, nextRead;
        private bool syncing, reading, expired, unavailable;
        private string warning;

        public UsageMonitor(Action<Quota, DateTimeOffset, bool, string, bool> render)
        {
            this.render = render;
            timer.Tick += delegate { Poll(true); };
        }

        public void Start()
        {
            ReadSession(); // Race the initial lookup for a quick first display.
            Poll(true);
        }
        public void Poll() { Poll(false); }
        private void Poll(bool scheduled)
        {
            if (lifetime.IsCancellationRequested) return;
            DateTimeOffset now = DateTimeOffset.UtcNow;
            if (current != null && !current.Current(now))
            {
                current = null;
                expired = true;
                nextSync = DateTimeOffset.MinValue;
            }
            if (!syncing && (scheduled || nextSync <= now || nextSync > now.Add(RefreshInterval))) Sync();
            else Show();
        }
        public void Show()
        {
            if (!lifetime.IsCancellationRequested)
                render(current, DateTimeOffset.UtcNow, syncing, warning, expired);
        }
        private async void ReadSession()
        {
            if (reading || unavailable || lifetime.IsCancellationRequested) return;
            var now = DateTimeOffset.UtcNow;
            if (nextRead > now && nextRead <= now.Add(RefreshInterval)) return;
            nextRead = now.Add(RefreshInterval);
            if (sessions == null) sessions = new Sessions(Environment.GetEnvironmentVariable("CODEX_HOME"));
            var reader = sessions;
            reading = true;
            try
            {
                var after = current == null ? DateTimeOffset.MinValue : current.Observed;
                var q = await Task.Run(() => reader.Latest(DateTimeOffset.UtcNow, after));
                if (lifetime.IsCancellationRequested || reader != sessions || unavailable || q == null ||
                    (current != null && current.Observed >= q.Observed)) return;
                // Leave cycle changes to the next scheduled request, never retry recursively.
                if (current != null && current.Reset != q.Reset && !current.Local) return;
                expired = false;
                current = q;
                Show();
            }
            catch (System.IO.IOException) { }
            catch (UnauthorizedAccessException) { }
            catch (System.Security.SecurityException) { }
            catch (ArgumentException) { }
            finally { reading = false; }
        }
        public async void Sync()
        {
            if (syncing || lifetime.IsCancellationRequested) return;
            syncing = true;
            // Measure from the beginning of the request. Network latency never adds
            // an extra polling cycle. A manual sync restarts the same timer.
            timer.Stop();
            nextSync = DateTimeOffset.UtcNow.Add(RefreshInterval);
            timer.Start();
            Show();
            var api = new CodexClient();
            Quota response = null;
            try
            {
                response = await Task.Run(() => api.Fetch(lifetime.Token));
            }
            catch (Exception) { /* The optional CLI can be offline, updating or shutting down. */ }
            if (lifetime.IsCancellationRequested) return;
            syncing = false;
            if (response != null)
            {
                sessions = null; // Release the index and reject a late startup read.
                unavailable = false;
                expired = false;
                if (current == null || response.Observed >= current.Observed || current.Reset != response.Reset)
                    current = response;
                warning = null;
            }
            else
            {
                if (api.MissingWindow) { sessions = null; current = null; unavailable = true; expired = false; }
                warning = api.Error ?? "无法连接 Codex，请稍后刷新。";
                if (!unavailable) ReadSession();
            }
            Show();
        }
        public void Dispose()
        {
            timer.Stop();
            lifetime.Cancel();
        }
    }
}
