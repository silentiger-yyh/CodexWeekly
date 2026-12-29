// Built by the .NET Framework compiler. Use the system shader compiler once at
// build time so a menu hover never parses or compiles a material on the UI thread.
using System;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;

internal static class MaterialCompiler
{
    [DllImport("d3dcompiler_47.dll", CharSet = CharSet.Ansi, ExactSpelling = true)]
    static extern int D3DCompile(byte[] source, UIntPtr length, string name, IntPtr macros, IntPtr include,
                                 string entry, string target, uint flags, uint flags2, out IntPtr code, out IntPtr log);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    delegate IntPtr BlobData(IntPtr self);
    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    delegate UIntPtr BlobSize(IntPtr self);

    static byte[] ReadBlob(IntPtr blob)
    {
        var table = Marshal.ReadIntPtr(blob);
        var data = (BlobData)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(table, 3 * IntPtr.Size),
                                                                   typeof(BlobData));
        var size = (BlobSize)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(table, 4 * IntPtr.Size),
                                                                   typeof(BlobSize));
        var bytes = new byte[checked((int)size(blob).ToUInt64())];
        Marshal.Copy(data(blob), bytes, 0, bytes.Length);
        return bytes;
    }

    static byte[] Compile(string name, string source, string entry)
    {
        byte[] bytes = Encoding.UTF8.GetBytes(source);
        IntPtr code = IntPtr.Zero, log = IntPtr.Zero;
        try
        {
            int result = D3DCompile(bytes, (UIntPtr)bytes.Length, name, IntPtr.Zero, IntPtr.Zero, entry, "cs_5_0", 0, 0,
                                    out code, out log);
            if (result < 0)
            {
                var details = log != IntPtr.Zero ? Encoding.UTF8.GetString(ReadBlob(log)) : result.ToString("X8");
                throw new InvalidDataException(name + " / " + entry + " failed: " + details);
            }
            return ReadBlob(code);
        }
        finally
        {
            if (log != IntPtr.Zero)
                Marshal.Release(log);
            if (code != IntPtr.Zero)
                Marshal.Release(code);
        }
    }

    public static int Main(string[] args)
    {
        try
        {
            string wrapper = File.ReadAllText("src/Windows/Rendering/Material.hlsl");
            string common = File.ReadAllText("themes/Shared/Material.inc");
            string trail = File.ReadAllText("themes/Shared/Trail.inc");
            string lens = File.ReadAllText("themes/Shared/Lens.inc");
            Directory.CreateDirectory(args[0]);
            for (int i = 1; i < args.Length; ++i)
            {
                string id = args[i];
                string theme = File.ReadAllText("themes/" + id + "/" + id + ".inc");
                string parts = common + (theme.Contains("#define HAS_TRAIL") ? trail : "") + theme + lens;
                string source = wrapper.Replace("#include \"Scene.inc\"", parts);
                byte channel = (byte)(theme.Contains("#define SECOND_CHANNEL 2")   ? 2
                                      : theme.Contains("#define SECOND_CHANNEL 1") ? 1
                                                                                   : 0);
                byte[] draw = Compile(id, source, "draw");
                byte[] bake = theme.Contains("#define BAKE") ? Compile(id, source, "bake") : new byte[0];
                using (var output = new BinaryWriter(File.Create(Path.Combine(args[0], id + ".bin"))))
                {
                    output.Write(channel);
                    output.Write(draw.Length);
                    output.Write(draw);
                    output.Write(bake.Length);
                    output.Write(bake);
                }
            }
            return 0;
        }
        catch (Exception error)
        {
            Console.Error.WriteLine(error.Message);
            return 1;
        }
    }
}
