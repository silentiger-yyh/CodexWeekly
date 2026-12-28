using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

namespace CodexWeekly
{
    internal static class ThemeMenu
    {
        internal static void CopyPixels(OrbArt art, Bitmap image)
        {
            var pixels = image.LockBits(new Rectangle(0, 0, art.Side, art.Side), ImageLockMode.WriteOnly,
                                        PixelFormat.Format32bppPArgb);
            try
            {
                Marshal.Copy(art.Pixels, 0, pixels.Scan0, art.Pixels.Length);
            }
            finally
            {
                image.UnlockBits(pixels);
            }
        }

        internal static Bitmap Thumbnail(OrbTheme theme, int size)
        {
            var art = new OrbArt(OrbArt.CanvasSize, theme);
            art.SetDial(41, 68);
            art.Render(new OrbMotion());
            using (var image = new Bitmap(art.Side, art.Side, PixelFormat.Format32bppPArgb))
            {
                CopyPixels(art, image);
                var icon = new Bitmap(size, size, PixelFormat.Format32bppPArgb);
                try
                {
                    using (var g = Graphics.FromImage(icon))
                    {
                        g.CompositingMode = CompositingMode.SourceCopy;
                        g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                        g.PixelOffsetMode = PixelOffsetMode.HighQuality;
                        g.DrawImage(image, new Rectangle(0, 0, size, size));
                    }
                    return icon;
                }
                catch
                {
                    icon.Dispose();
                    throw;
                }
            }
        }
    }
}
