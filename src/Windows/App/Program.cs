using System;
using System.IO;
using System.Reflection;
using System.Threading;
using System.Windows.Threading;
using Forms = System.Windows.Forms;

[assembly:AssemblyTitle("Codex 周额度")]
[assembly:AssemblyDescription("Codex 每周额度与匀速参考点")]
[assembly:AssemblyProduct("Codex Weekly")]
[assembly:AssemblyVersion("1.19.0.0")]
[assembly:System.Runtime.Versioning.TargetFramework(".NETFramework,Version=v4.8")]

namespace CodexWeekly
{
    internal static class Program
    {
        [STAThread]
        public static void Main(string[] args)
        {
            bool first;
            using (var signal =
                       new EventWaitHandle(false, EventResetMode.AutoReset,
                                           @"Local\CodexWeekly-Show-59AF95C4-95E5-4451-9C2D-8980B9B697CE", out first))
            {
                if (!first)
                {
                    signal.Set();
                    return;
                }
                Forms.Application.EnableVisualStyles();
                using (var app = new Widget(
                           Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                                        "CodexWeekly", "window.txt")))
                {
                    var wait = ThreadPool.RegisterWaitForSingleObject(signal, delegate { app.Post(app.Reveal); }, null,
                                                                      Timeout.Infinite, false);
                    try
                    {
                        app.Post(delegate {
                            app.Start(Array.IndexOf(args, "--ball") >= 0);
                            if (args.Length == 2 && args[0] == "--notify-ready")
                                app.Post(delegate { app.NotifyReady(args[1]); });
                        });
                        Dispatcher.Run();
                    }
                    finally
                    {
                        wait.Unregister(null);
                    }
                }
            }
        }
    }
}
