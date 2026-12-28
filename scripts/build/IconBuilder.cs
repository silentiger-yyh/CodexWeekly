using System;
using System.IO;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;

// Package the shared app mark for Explorer and the notification area.
internal static class IconBuilder
{
    [STAThread]
    static void Main(string[] args)
    {
        var source =
            BitmapFrame.Create(new Uri(Path.GetFullPath(args[1])), BitmapCreateOptions.None, BitmapCacheOption.OnLoad);
        var art = new DrawingVisual();
        RenderOptions.SetBitmapScalingMode(art, BitmapScalingMode.HighQuality);
        using (var dc = art.RenderOpen())
        {
            dc.DrawImage(source, new Rect(0, 0, 24, 24));
        }
        int[] sizes = { 16, 20, 24, 32, 40, 48, 64, 128, 256 };
        using (var writer = new BinaryWriter(File.Create(args[0])))
        {
            writer.Write((short)0);
            writer.Write((short)1);
            writer.Write((short)sizes.Length);
            int offset = 6 + 16 * sizes.Length;
            var data = new MemoryStream();
            foreach (int size in sizes)
            {
                var bitmap = new RenderTargetBitmap(size, size, size * 4, size * 4, PixelFormats.Pbgra32);
                bitmap.Render(art);
                var png = new PngBitmapEncoder();
                png.Frames.Add(BitmapFrame.Create(bitmap));
                int start = (int)data.Position;
                using (var image = new MemoryStream())
                {
                    png.Save(image);
                    image.WriteTo(data);
                }
                writer.Write((byte)size);
                writer.Write((byte)size);
                writer.Write((ushort)0);
                writer.Write((short)1);
                writer.Write((short)32);
                writer.Write((int)data.Position - start);
                writer.Write(offset + start);
            }
            writer.Write(data.ToArray());
        }
    }
}
