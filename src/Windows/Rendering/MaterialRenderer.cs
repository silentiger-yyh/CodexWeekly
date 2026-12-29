using System;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;

namespace CodexWeekly
{
    // The desktop and the single hover preview share the UI thread and a device.
    // Keep only the last field for reuse across a change of theme or DPI.
    internal sealed class MaterialRenderer : IDisposable
    {
        const int FieldSize = 128;
        static ComputeDevice shared;
        static int owners, sharedChannel = -1;
        static IntPtr sharedField;
        static bool unavailable;

        int side;
        readonly bool test;
        ComputeDevice gpu;
        IntPtr program, field, atlas, image, output, staging;
        ComputeDevice.Frame last;
        bool pending;

        internal static MaterialRenderer TryCreate(int pixels, OrbTheme theme, MaterialRenderer reusable)
        {
            if (unavailable)
                return null;
            try
            {
                if (reusable == null)
                    return new MaterialRenderer(pixels, theme, false);
                reusable.Resize(pixels);
                return reusable;
            }
            catch (Exception error)
            {
                // No WARP fallback for a real desktop: expensive effects on the CPU
                // would defeat the power savings of the original software faces.
                Trace.WriteLine("Material " + theme.Id + ": " + error.Message);
                if (error is NotSupportedException || error is DllNotFoundException ||
                    error is EntryPointNotFoundException)
                    unavailable = true;
                return null;
            }
        }

        internal MaterialRenderer(int pixels, OrbTheme theme, bool referenceDevice)
        {
            test = referenceDevice;
            try
            {
                if (test)
                    gpu = new ComputeDevice(true);
                else
                {
                    if (shared == null)
                        shared = new ComputeDevice(false);
                    gpu = shared;
                    ++owners;
                }
                string path = "Materials." + theme.Id + ".bin";
                using (Stream source = typeof(MaterialRenderer).Assembly.GetManifestResourceStream(path))
                {
                    if (source == null)
                        throw new FileNotFoundException(path);
                    using (var reader = new BinaryReader(source))
                    {
                        int channel = reader.ReadByte();
                        field = AcquireField(channel);
                        program = gpu.Shader(reader.ReadBytes(reader.ReadInt32()));
                        int bakeSize = reader.ReadInt32();
                        if (bakeSize > 0)
                            Bake(reader.ReadBytes(bakeSize));
                    }
                }
                Resize(pixels);
            }
            catch
            {
                Dispose();
                throw;
            }
        }

        // A size or monitor change only replaces the two small frame surfaces.
        // The shader, noise volume and precomputed scene are independent of DPI.
        internal void Resize(int pixels)
        {
            if (side == pixels)
                return;
            ReleaseSurface();
            image = gpu.Surface(pixels, ComputeDevice.Color, false);
            output = gpu.View(image, true);
            staging = gpu.Surface(pixels, ComputeDevice.Color, true);
            side = pixels;
        }

        void ReleaseSurface()
        {
            pending = false;
            side = 0;
            ComputeDevice.Release(ref staging);
            ComputeDevice.Release(ref output);
            ComputeDevice.Release(ref image);
        }

        static byte Next(ref uint seed)
        {
            seed ^= seed << 13;
            seed ^= seed >> 17;
            seed ^= seed << 5;
            return (byte)(seed >> 24);
        }

        IntPtr AcquireField(int channel)
        {
            if (!test && sharedChannel == channel && sharedField != IntPtr.Zero)
            {
                Marshal.AddRef(sharedField);
                return sharedField;
            }
            // Same xorshift sequence as Metal, including the discarded channels.
            int stride = channel == 0 ? 1 : 2;
            var data = new byte[FieldSize * FieldSize * FieldSize * stride];
            uint seed = 19830719;
            for (int i = 0; i < data.Length; i += stride)
            {
                data[i] = Next(ref seed);
                byte green = Next(ref seed), blue = Next(ref seed);
                if (channel != 0)
                    data[i + 1] = channel == 1 ? green : blue;
                Next(ref seed);
            }
            IntPtr result = gpu.Field(data, FieldSize, stride);
            if (!test)
            {
                ComputeDevice.Release(ref sharedField);
                sharedChannel = channel;
                sharedField = result;
                Marshal.AddRef(sharedField);
            }
            return result;
        }

        void Bake(byte[] bytes)
        {
            // Evaluate scenery once per material. Keep a smaller atlas for
            // software reference tests which only validate a tiny thumbnail.
            int size = test ? 160 : 1280;
            IntPtr texture = IntPtr.Zero, writable = IntPtr.Zero, shader = IntPtr.Zero;
            try
            {
                var frame = new ComputeDevice.Frame();
                texture = gpu.Surface(size, ComputeDevice.HalfColor, false);
                writable = gpu.View(texture, true);
                shader = gpu.Shader(bytes);
                gpu.Draw(shader, field, IntPtr.Zero, writable, size, ref frame);
                atlas = gpu.View(texture, false);
            }
            finally
            {
                ComputeDevice.Release(ref shader);
                ComputeDevice.Release(ref writable);
                ComputeDevice.Release(ref texture);
            }
        }

        internal bool Render(int[] pixels, OrbMotion motion, double actual, double expected)
        {
            if (pixels.Length != side * side)
                throw new ArgumentException("Unexpected material frame size.");
            var frame = new ComputeDevice.Frame { Time = (float)(motion.Phase % 12 / 12),
                                                  Remaining = actual < 0 ? -1 : (float)(actual / 100),
                                                  Pace = actual < 0 ? -1 : (float)(expected / 100),
                                                  Samples = side <= 144 ? 3 : (side <= 288 ? 2 : 1),
                                                  X = (float)motion.X,
                                                  Y = (float)-motion.Y,
                                                  Hover = (float)motion.Hover };
            // Layered windows need CPU-visible pixels. Consume the previous copy
            // before dispatching the next one, with no wait on an animation tick.
            // A new reading or a still must be presented immediately.
            bool pipelined = pending && frame.Time > 0 && frame.Time != last.Time &&
                             frame.Remaining == last.Remaining && frame.Pace == last.Pace && !test;
            if (pipelined && !gpu.Read(staging, pixels, side, false))
                return false;
            gpu.Draw(program, field, atlas, output, side, ref frame);
            gpu.Stage(image, staging, pipelined);
            if (!pipelined)
                gpu.Read(staging, pixels, side, true);
            pending = true;
            last = frame;
            return true;
        }

        public void Dispose()
        {
            if (gpu == null)
                return;
            gpu.Unbind();
            ReleaseSurface();
            ComputeDevice.Release(ref atlas);
            ComputeDevice.Release(ref program);
            ComputeDevice.Release(ref field);
            if (test)
                gpu.Dispose();
            else if (--owners == 0)
            {
                ComputeDevice.Release(ref sharedField);
                sharedChannel = -1;
                shared.Dispose();
                shared = null;
            }
            gpu = null;
        }
    }
}
