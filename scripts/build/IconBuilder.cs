using System;
using System.IO;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;

// Build-time helper. Render the same vector artwork for the file and notification area.
internal static class IconBuilder
{
    [STAThread]
    static void Main(string[] args)
    {
        var art = new DrawingVisual();
        using (var dc = art.RenderOpen())
        {
            var background = new SolidColorBrush(Color.FromRgb(25,32,39));
            var track = new SolidColorBrush(Color.FromRgb(70,83,97));
            var filled = new SolidColorBrush(Color.FromRgb(112,229,193));
            var marker = new SolidColorBrush(Color.FromRgb(255,202,112));
            dc.DrawRoundedRectangle(background, null, new Rect(0,0,24,24), 7, 7);
            dc.DrawEllipse(null, new Pen(track, 3.5), new Point(12,12), 7.5, 7.5);
            var pen = new Pen(filled, 3.5) { StartLineCap = PenLineCap.Round, EndLineCap = PenLineCap.Round };
            dc.DrawGeometry(null, pen, Geometry.Parse("M12,4.5 A7.5,7.5 0 1 0 19.5,12"));
            dc.DrawEllipse(marker, new Pen(background, 1.4), new Point(17.3,6.7), 3.6, 3.6);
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
                var bitmap = new RenderTargetBitmap(size, size, size*4, size*4, PixelFormats.Pbgra32);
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
