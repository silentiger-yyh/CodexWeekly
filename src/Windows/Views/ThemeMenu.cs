using System.Drawing;
using System.IO;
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
            // Opening the gallery must not allocate 20 live devices or scenery maps.
            string name = "ThemeIcons." + theme.Id.ToLowerInvariant() + ".png";
            using (Stream source = typeof(ThemeMenu).Assembly.GetManifestResourceStream(name))
            using (var image = source != null ? new Bitmap(source) :
                   new Bitmap(OrbArt.CanvasSize, OrbArt.CanvasSize, PixelFormat.Format32bppPArgb))
            {
                if (source == null)
                {
                    using (var art = new OrbArt(OrbArt.CanvasSize, theme))
                    {
                        art.SetDial(41, 68);
                        art.Render(new OrbMotion());
                        CopyPixels(art, image);
                    }
                }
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
