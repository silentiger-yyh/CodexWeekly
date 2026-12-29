using System;
using System.Runtime.InteropServices;

namespace CodexWeekly
{
    // The .NET Framework has no managed D3D11 interfaces. Keep the Windows SDK
    // ABI in one place. The slot numbers below include IUnknown and inherited
    // methods in the ID3D11Device and ID3D11DeviceContext vtables (d3d11.h).
    internal sealed class ComputeDevice : IDisposable
    {
        internal const int HalfColor = 10, Color = 28, Red = 61, RedGreen = 49;
        const int ShaderResource = 8, UnorderedAccess = 128, ConstantBuffer = 4;
        const int ReadAccess = 0x20000, Staging = 3;

        [StructLayout(LayoutKind.Sequential)]
        struct Texture2D
        {
            internal int Width, Height, Mips, Layers, Format, Samples, Quality, Usage, Bind, Access, Misc;
        }
        [StructLayout(LayoutKind.Sequential)]
        struct Texture3D
        {
            internal int Width, Height, Depth, Mips, Format, Usage, Bind, Access, Misc;
        }
        [StructLayout(LayoutKind.Sequential)]
        struct BufferDesc
        {
            internal int Bytes, Usage, Bind, Access, Misc, Stride;
        }
        [StructLayout(LayoutKind.Sequential)]
        struct Sampler
        {
            internal int Filter, U, V, W;
            internal float Bias;
            internal int Anisotropy, Comparison;
            internal float R, G, B, A, MinLod, MaxLod;
        }
        [StructLayout(LayoutKind.Sequential)]
        struct Subresource
        {
            internal IntPtr Data;
            internal int RowPitch, SlicePitch;
        }
        [StructLayout(LayoutKind.Sequential)]
        internal struct Frame
        {
            internal float Time, Remaining, Pace, Samples;
            internal float X, Y, Hover, Highlight;
        }

        [DllImport("d3d11.dll", ExactSpelling = true)]
        static extern int D3D11CreateDevice(IntPtr adapter, int type, IntPtr module, int flags, IntPtr levels,
                                            int count, int version, out IntPtr device, out int level,
                                            out IntPtr context);

        // Delegates use the default Windows calling convention (stdcall). Bind
        // once, so per-frame calls require neither reflection nor managed arrays.
        delegate int CreateBuffer(IntPtr device, ref BufferDesc desc, IntPtr data, out IntPtr result);
        delegate int Create2D(IntPtr device, ref Texture2D desc, IntPtr data, out IntPtr result);
        delegate int Create3D(IntPtr device, ref Texture3D desc, ref Subresource data, out IntPtr result);
        delegate int CreateView(IntPtr device, IntPtr texture, IntPtr desc, out IntPtr result);
        delegate int CreateShader(IntPtr device, IntPtr bytes, UIntPtr length, IntPtr linkage, out IntPtr result);
        delegate int CreateSampler(IntPtr device, ref Sampler desc, out IntPtr result);
        delegate void SetSlot(IntPtr context, int first, int count, ref IntPtr resource);
        delegate void SetImage(IntPtr context, int first, int count, ref IntPtr image, IntPtr offsets);
        delegate void SetShader(IntPtr context, IntPtr shader, IntPtr instances, int count);
        delegate void Dispatch(IntPtr context, int x, int y, int z);
        delegate void Update(IntPtr context, IntPtr resource, int index, IntPtr box, ref Frame data, int row,
                             int depth);
        delegate void Copy(IntPtr context, IntPtr destination, IntPtr source);
        delegate int Map(IntPtr context, IntPtr resource, int index, int access, int flags, out Subresource mapped);
        delegate void Unmap(IntPtr context, IntPtr resource, int index);
        delegate void Clear(IntPtr context);

        static T Method<T>(IntPtr instance, int slot)
            where T : class
        {
            var address = Marshal.ReadIntPtr(Marshal.ReadIntPtr(instance), slot * IntPtr.Size);
            return (T)(object)Marshal.GetDelegateForFunctionPointer(address, typeof(T));
        }

        IntPtr device, context, constants, wrap, clamp;
        readonly Create2D create2D;
        readonly Create3D create3D;
        readonly CreateView createInput, createOutput;
        readonly CreateShader createShader;
        readonly SetSlot setResources, setSamplers, setConstants;
        readonly SetImage setImage;
        readonly SetShader setShader;
        readonly Dispatch dispatch;
        readonly Update update;
        readonly Copy copy;
        readonly Map map;
        readonly Unmap unmap;
        readonly Clear clear, flush;

        internal ComputeDevice(bool useWarp)
        {
            try
            {
                int level;
                // WARP is reserved for offscreen checks on headless test runners.
                int driver = useWarp ? 5 : 1;
                Check(D3D11CreateDevice(IntPtr.Zero, driver, IntPtr.Zero, 0, IntPtr.Zero, 0, 7, out device, out level,
                                        out context));
                if (level < 0xb000)
                    throw new NotSupportedException("Shader Model 5 requires feature level 11.");
                create2D = Method<Create2D>(device, 5);
                create3D = Method<Create3D>(device, 6);
                createInput = Method<CreateView>(device, 7);
                createOutput = Method<CreateView>(device, 8);
                createShader = Method<CreateShader>(device, 18);
                var createSampler = Method<CreateSampler>(device, 23);
                var createBuffer = Method<CreateBuffer>(device, 3);

                map = Method<Map>(context, 14);
                unmap = Method<Unmap>(context, 15);
                dispatch = Method<Dispatch>(context, 41);
                copy = Method<Copy>(context, 47);
                update = Method<Update>(context, 48);
                setResources = Method<SetSlot>(context, 67);
                setImage = Method<SetImage>(context, 68);
                setShader = Method<SetShader>(context, 69);
                setSamplers = Method<SetSlot>(context, 70);
                setConstants = Method<SetSlot>(context, 71);
                clear = Method<Clear>(context, 110);
                flush = Method<Clear>(context, 111);

                var buffer = new BufferDesc { Bytes = Marshal.SizeOf(typeof(Frame)), Bind = ConstantBuffer };
                Check(createBuffer(device, ref buffer, IntPtr.Zero, out constants));
                var sampler = new Sampler { Filter = 0x15, U = 1, V = 1, W = 1, Anisotropy = 1, Comparison = 1 };
                Check(createSampler(device, ref sampler, out wrap));
                sampler.U = sampler.V = sampler.W = 3;
                Check(createSampler(device, ref sampler, out clamp));
            }
            catch
            {
                Dispose();
                throw;
            }
        }

        static void Check(int result)
        {
            if (result < 0)
                Marshal.ThrowExceptionForHR(result);
        }

        internal IntPtr Shader(byte[] bytes)
        {
            IntPtr shader;
            var data = GCHandle.Alloc(bytes, GCHandleType.Pinned);
            try
            {
                Check(createShader(device, data.AddrOfPinnedObject(), (UIntPtr)bytes.Length, IntPtr.Zero, out shader));
                return shader;
            }
            finally
            {
                data.Free();
            }
        }

        internal IntPtr Field(byte[] bytes, int size, int channels)
        {
            var desc = new Texture3D {
                Width = size, Height = size,        Depth = size, Mips = 1, Format = channels == 1 ? Red : RedGreen,
                Usage = 1,    Bind = ShaderResource
            };
            IntPtr texture = IntPtr.Zero;
            var data = GCHandle.Alloc(bytes, GCHandleType.Pinned);
            try
            {
                var initial = new Subresource { Data = data.AddrOfPinnedObject(), RowPitch = size * channels,
                                                SlicePitch = size * size * channels };
                Check(create3D(device, ref desc, ref initial, out texture));
                return View(texture, false);
            }
            finally
            {
                Release(ref texture);
                data.Free();
            }
        }

        internal IntPtr Surface(int side, int format, bool readback)
        {
            var desc =
                new Texture2D { Width = side,
                                Height = side,
                                Mips = 1,
                                Layers = 1,
                                Format = format,
                                Samples = 1,
                                Usage = readback ? Staging : 0,
                                Access = readback ? ReadAccess : 0,
                                Bind = readback ? 0 : UnorderedAccess | (format == HalfColor ? ShaderResource : 0) };
            IntPtr result;
            Check(create2D(device, ref desc, IntPtr.Zero, out result));
            return result;
        }

        internal IntPtr View(IntPtr texture, bool writable)
        {
            IntPtr result;
            var create = writable ? createOutput : createInput;
            Check(create(device, texture, IntPtr.Zero, out result));
            return result;
        }

        internal void Draw(IntPtr shader, IntPtr field, IntPtr scenery, IntPtr image, int side, ref Frame frame)
        {
            update(context, constants, 0, IntPtr.Zero, ref frame, 0, 0);
            setConstants(context, 0, 1, ref constants);
            setSamplers(context, 0, 1, ref wrap);
            setSamplers(context, 1, 1, ref clamp);
            setResources(context, 0, 1, ref field);
            setResources(context, 1, 1, ref scenery);
            setImage(context, 0, 1, ref image, IntPtr.Zero);
            setShader(context, shader, IntPtr.Zero, 0);
            int groups = (side + 7) / 8;
            dispatch(context, groups, groups, 1);
            // The same surface can now be sampled or copied to a staging texture.
            IntPtr none = IntPtr.Zero;
            setImage(context, 0, 1, ref none, IntPtr.Zero);
        }

        internal void Stage(IntPtr source, IntPtr destination, bool asynchronous)
        {
            copy(context, destination, source);
            // A layered window has no swap-chain Present to flush the copy.
            if (asynchronous)
                flush(context);
        }

        internal bool Read(IntPtr surface, int[] pixels, int side, bool wait)
        {
            Subresource mapped;
            int result = map(context, surface, 0, 1, wait ? 0 : 0x100000, out mapped);
            if (result == unchecked((int)0x887A000A))
                return false; // DXGI_ERROR_WAS_STILL_DRAWING
            Check(result);
            try
            {
                if (mapped.RowPitch == side * 4)
                    Marshal.Copy(mapped.Data, pixels, 0, pixels.Length);
                else
                    for (int y = 0; y < side; ++y)
                        Marshal.Copy(IntPtr.Add(mapped.Data, mapped.RowPitch * y), pixels, y * side, side);
                return true;
            }
            finally
            {
                unmap(context, surface, 0);
            }
        }

        internal void Unbind()
        {
            clear(context);
        }

        internal static void Release(ref IntPtr value)
        {
            if (value != IntPtr.Zero)
                Marshal.Release(value);
            value = IntPtr.Zero;
        }

        public void Dispose()
        {
            if (clear != null && context != IntPtr.Zero)
                clear(context);
            Release(ref clamp);
            Release(ref wrap);
            Release(ref constants);
            Release(ref context);
            Release(ref device);
        }
    }
}
