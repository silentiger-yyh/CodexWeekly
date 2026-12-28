using System;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Text;
using System.Threading;
using Microsoft.Win32;

namespace CodexWeekly
{
    internal sealed class CodexClient
    {
        // Resolve the genuine installed desktop package on each sync so app upgrades work.
        public static string FindCli()
        {
            const string repository = @"Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\Repository\Packages";
            try
            {
                using (var packages = Registry.CurrentUser.OpenSubKey(repository))
                {
                    if (packages != null)
                    foreach (var name in packages.GetSubKeyNames()
                        .Where(n => n.StartsWith("OpenAI.Codex_", StringComparison.OrdinalIgnoreCase)
                            && n.EndsWith("__2p2nqsd0c76g0", StringComparison.OrdinalIgnoreCase))
                        .OrderByDescending(n => n))
                    using (var pkg = packages.OpenSubKey(name))
                    {
                        string root = pkg == null ? null : pkg.GetValue("PackageRootFolder") as string;
                        if (String.IsNullOrEmpty(root) || !Path.IsPathRooted(root) ||
                            !String.Equals(Path.GetFileName(root), name, StringComparison.OrdinalIgnoreCase)) continue;
                        string exe = Path.Combine(root, "app", "resources", "codex.exe");
                        if (File.Exists(exe)) return exe;
                    }
                }
            }
            catch (System.Security.SecurityException) { }
            catch (UnauthorizedAccessException) { }
            catch (IOException) { }
            string local = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
            foreach (string candidate in new[] {
                Path.Combine(local, "Programs", "Codex", "resources", "codex.exe"),
                Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles),
                    "Codex", "resources", "codex.exe"),
                Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile),
                    ".local", "bin", "codex.exe")
            }) if (File.Exists(candidate)) return candidate;
            return null;
        }

        public string Error { get; private set; }
        public bool MissingWindow { get; private set; }
        public Quota Fetch(CancellationToken cancel)
        {
            Error = "同步未完成，请检查 Codex 登录状态或网络后重试。";
            string binary = FindCli();
            if (binary == null)
            {
                Error = "未找到 Codex 命令行。请打开 Codex 并登录。";
                return null;
            }
            var info = new ProcessStartInfo(binary, "app-server --stdio") {
                CreateNoWindow = true, UseShellExecute = false,
                RedirectStandardError = true, RedirectStandardOutput = true, RedirectStandardInput = true,
                StandardOutputEncoding = Encoding.UTF8, WorkingDirectory = Path.GetDirectoryName(binary)
            };
            using (var p = new Process { StartInfo = info })
            {
                cancel.ThrowIfCancellationRequested();
                p.Start();
                try
                {
                    p.ErrorDataReceived += delegate { }; // Never retain or forward diagnostic output.
                    p.BeginErrorReadLine();
                    using (cancel.Register(delegate { CloseHelper(p); }))
                    {
                        var clock = Stopwatch.StartNew();
                        // Use explicit UTF-8 with no BOM independent of the Windows console code page.
                        var input = p.StandardInput.BaseStream;
                        Send(input, "{\"id\":1,\"method\":\"initialize\",\"params\":{\"clientInfo\":{\"name\":\"weekly_quota_widget\",\"title\":\"Weekly Quota\",\"version\":\"1.19.0\"}}}");
                        while (!cancel.IsCancellationRequested)
                        {
                            int timeout = 20000 - (int)clock.ElapsedMilliseconds;
                            var read = p.StandardOutput.ReadLineAsync();
                            if (timeout <= 0 || !read.Wait(timeout, cancel))
                            {
                                Error = "查询超时，稍后会自动重试。";
                                return null;
                            }
                            string line = read.Result;
                            if (line == null) break;
                            var message = Json.Parse(line);
                            object id = Json.Get(message, "id");
                            if (Json.Get(message, "error") != null) return null;
                            if (Object.Equals(id, 1))
                            {
                                Send(input, "{\"method\":\"initialized\",\"params\":{}}");
                                Send(input, "{\"id\":2,\"method\":\"account/rateLimits/read\",\"params\":{}}");
                            }
                            if (Object.Equals(id, 2))
                            {
                                var q = Json.FromApi(Json.Child(message, "result"), DateTimeOffset.UtcNow);
                                MissingWindow = q == null;
                                Error = q == null ? "当前账户没有可用的 7 天额度数据。" : null;
                                return q;
                            }
                        }
                    }
                }
                finally
                {
                    try { p.StandardInput.Close(); } catch (IOException) { }
                    if (!p.WaitForExit(1200)) CloseHelper(p);
                }
                return null;
            }
        }
        private static void CloseHelper(Process p)
        {
            try { if (!p.HasExited) p.Kill(); }
            catch (InvalidOperationException) { }
            catch (System.ComponentModel.Win32Exception) { }
        }
        private static void Send(Stream stream, string json)
        {
            byte[] bytes = Encoding.UTF8.GetBytes(json + "\n");
            stream.Write(bytes, 0, bytes.Length);
            stream.Flush();
        }
    }
}
