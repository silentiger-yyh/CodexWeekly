using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text;

namespace CodexWeekly
{
    internal sealed class Sessions
    {
        private readonly string folder;
        private struct Stamp { public long Length, Modified; }
        private Dictionary<string, Stamp> previous;
        // A single reader runs on the monitor's background task. Keep both
        // buffers below the large object heap threshold and reuse across files.
        private readonly byte[] page = new byte[16384], row = new byte[65536];
        private static readonly byte[] UsageKey = Encoding.ASCII.GetBytes("\"token_count\"");
        private static readonly byte[] LimitKey = Encoding.ASCII.GetBytes("\"rate_limits\"");
        public Sessions(string home)
        {
            if (String.IsNullOrWhiteSpace(home))
                home = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), ".codex");
            folder = Path.Combine(home, "sessions");
        }

        private static bool Contains(byte[] bytes, int first, byte[] key)
        {
            for (int i=first;i<=bytes.Length-key.Length;i++)
            {
                if (bytes[i]!=key[0]) continue;
                int j=1;
                while (j<key.Length && bytes[i+j]==key[j]) j++;
                if (j==key.Length) return true;
            }
            return false;
        }
        private Quota ParseRow(int count,DateTimeOffset now)
        {
            int first=row.Length-count;
            if (count<80 || first<0 || row[first]!='{' ||
                !Contains(row,first,UsageKey) || !Contains(row,first,LimitKey)) return null;
            return Json.FromEvent(Encoding.UTF8.GetString(row,first,count),now);
        }
        // Read backwards, stopping at the newest usable event. Do not decode
        // full transcripts, partial records or lines larger than 64 KiB.
        private Quota ReadTail(FileInfo file, DateTimeOffset now)
        {
            const int maxBytes = 512 * 1024;
            using (var stream = new FileStream(file.FullName, FileMode.Open, FileAccess.Read,
                FileShare.ReadWrite | FileShare.Delete))
            {
                long cursor=stream.Length, stop=Math.Max(0,cursor-maxBytes);
                int used=0;
                while (cursor>stop)
                {
                    int n=(int)Math.Min(page.Length,cursor-stop);
                    cursor-=n;
                    stream.Position=cursor;
                    int read=0;
                    while(read<n)
                    {
                        int add=stream.Read(page,read,n-read);
                        if(add==0) return null;
                        read+=add;
                    }
                    for(int i=n-1;i>=0;--i)
                    {
                        byte b=page[i];
                        if(b=='\n')
                        {
                            Quota q=ParseRow(used,now);
                            if(q!=null)return q;
                            used=0;
                        }
                        else if(++used<=row.Length) row[row.Length-used]=b;
                    }
                }
                return stop==0 ? ParseRow(used,now) : null;
            }
        }

        public Quota Latest(DateTimeOffset now, DateTimeOffset after)
        {
            if (!Directory.Exists(folder)) return null;
            // On Windows an open log can grow for hours before its modification time changes.
            // Compare sizes as well. Only compare event timestamps when choosing the newest data.
            var entries=new Dictionary<string,Stamp>(StringComparer.OrdinalIgnoreCase);
            var changed=new List<FileInfo>();
            long earliest=now.UtcDateTime.AddDays(-8).Ticks;
            foreach(var file in new DirectoryInfo(folder).EnumerateFiles("*.jsonl",SearchOption.AllDirectories))
            {
                var stamp=new Stamp{Length=file.Length,Modified=file.LastWriteTimeUtc.Ticks};
                entries[file.FullName]=stamp;
                Stamp last;
                if(previous==null ? stamp.Modified>=earliest :
                    !previous.TryGetValue(file.FullName,out last) || last.Length!=stamp.Length || last.Modified!=stamp.Modified)
                    changed.Add(file);
            }
            var files = changed.OrderByDescending(f => f.LastWriteTimeUtc).Take(10).ToArray();
            Quota best = null;
            foreach (var file in files)
            {
                try
                {
                    Quota q;
                    try { q=ReadTail(file,now); }
                    finally { Array.Clear(page,0,page.Length);Array.Clear(row,0,row.Length); }
                    if (q != null && q.Observed > after && (best == null || q.Observed > best.Observed)) best = q;
                }
                catch (IOException) { entries.Remove(file.FullName); }
                catch (UnauthorizedAccessException) { entries.Remove(file.FullName); }
            }
            previous = entries;
            return best;
        }
    }
}
