/// Buffers, textures, pipelines and draws. A draw names everything it needs, so nothing is left over from the one before.
module engine.gpu.gpu;

import engine.gpu.gl : Gl, loadGl;
import engine.platform.window : FindFunction;

struct Buffer
{
    package uint name;
}

struct Texture
{
    package uint name;
}

enum TextureFormat : ubyte
{
    rgba8, bc1, bc1Cutout, bc2, bc3,
}

struct TextureShape
{
    TextureFormat format;
    uint width, height;
    uint levels = 1;
    bool repeatU, repeatV;
}

enum AttributeKind : ubyte
{
    float1, float2, float3, float4,
    bytes4,             /// 0 to 1
    counts4,            /// four bytes as whole numbers
}

struct Attribute
{
    uint location;
    uint slot;          /// which vertex buffer
    AttributeKind kind;
    uint offset;
}

struct VertexSlot
{
    uint stride;
    bool perInstance;
}

enum BlendMode : ubyte
{
    none, alpha, add, addAlpha, multiply, multiplyTwice,
}

/// Near things have depth 1 and the farthest 0.
enum DepthMode : ubyte
{
    testAndWrite, test, none,
    same,               /// only what was the nearest already
}

struct PipelineShape
{
    string name;
    string vertexShader, fragmentShader;
    const(Attribute)[] attributes;
    const(VertexSlot)[] slots;
    BlendMode blend;
    DepthMode depth;
    bool twoSided;
    bool coverage;      /// alpha decides how many of a pixel's samples are covered
    bool unseen;        /// leaves its depth and no colour
}

struct Pipeline
{
    package uint program, layout;
    package BlendMode blend;
    package DepthMode depth;
    package bool twoSided, coverage, unseen;
    package const(VertexSlot)[] slots;
}

/// A picture to draw into, with depth and several samples a pixel.
struct Target
{
    package uint frame, colour, depth;
    uint width, height;
}

struct Draw
{
    const(Buffer)[] vertices;       /// one for each slot of the pipeline
    Buffer indices;                 /// 32 bits each
    uint firstIndex, indexCount;
    uint instances = 1, firstInstance;
    const(Texture)[] textures;      /// for units 0, 1, ...
}

final class Gpu
{
    private Gl gl;
    private string[] messages;
    /// What the driver was last told, since every word to it takes time and most draws are like the one before.
    private Pipeline now;
    private bool isKnown;
    private uint[16] pictures;          /// by unit
    private uint[3][] held;             /// by layout: its vertices, and its indices last

    this(FindFunction find)
    {
        gl = loadGl(find);
        gl.DebugMessageCallback(&remember, cast(const(void)*) this);
        gl.Enable(0x92E0);      // debug output
        gl.Enable(0x8242);      // at once, inside the call that caused it
        gl.Enable(0x809D);      // several samples
        gl.Enable(0x884F);      // smooth cube edges
        gl.ClipControl(0x8CA1, 0x935F);     // depth from 0 to 1
        gl.PixelStorei(0x0CF5, 1);
        gl.PixelStorei(0x0D05, 1);
    }

    /// What the driver complained about since the last call. Empty when all is well.
    string[] takeComplaints()
    {
        auto taken = messages;
        messages = null;
        return taken;
    }

    Buffer createBuffer(const(void)[] content)
    {
        Buffer buffer;
        gl.CreateBuffers(1, &buffer.name);
        gl.NamedBufferStorage(buffer.name, content.length, content.ptr, 0);
        return buffer;
    }

    /// For content that is new every frame.
    Buffer createChangingBuffer()
    {
        Buffer buffer;
        gl.CreateBuffers(1, &buffer.name);
        return buffer;
    }

    void replace(Buffer buffer, const(void)[] content)
    {
        gl.NamedBufferData(buffer.name, content.length, content.ptr, 0x88E0);
    }

    Texture createTexture(const TextureShape shape, const(ubyte[])[] levels)
    {
        Texture texture;
        gl.CreateTextures(0x0DE1, 1, &texture.name);
        gl.TextureStorage2D(texture.name, cast(int) levels.length, internalFormat(shape.format), shape.width, shape.height);
        foreach (level, pixels; levels)
        {
            const width = side(shape.width, level), height = side(shape.height, level);
            if (shape.format == TextureFormat.rgba8)
                gl.TextureSubImage2D(texture.name, cast(int) level, 0, 0, width, height, rgba, unsignedByte, pixels.ptr);
            else
                gl.CompressedTextureSubImage2D(texture.name, cast(int) level, 0, 0, width, height, internalFormat(shape.format),
                    cast(int) pixels.length, pixels.ptr);
        }
        sample(texture, shape, levels.length > 1);
        return texture;
    }

    /// Many pictures of one size, four bytes a pixel, without smaller copies.
    Texture createTextureArray(uint width, uint height, uint count, const(ubyte)[] pixels)
    in (pixels.length == size_t(width) * height * count * 4)
    {
        Texture texture;
        gl.CreateTextures(0x8C1A, 1, &texture.name);
        gl.TextureStorage3D(texture.name, 1, internalFormat(TextureFormat.rgba8), width, height, count);
        gl.TextureSubImage3D(texture.name, 0, 0, 0, 0, width, height, count, rgba, unsignedByte, pixels.ptr);
        sample(texture, TextureShape(TextureFormat.rgba8, width, height), false);
        return texture;
    }

    Pipeline createPipeline(const PipelineShape shape)
    {
        Pipeline pipeline;
        pipeline.program = link(shape);
        pipeline.blend = shape.blend;
        pipeline.depth = shape.depth;
        pipeline.twoSided = shape.twoSided;
        pipeline.coverage = shape.coverage;
        pipeline.unseen = shape.unseen;
        pipeline.slots = shape.slots.dup;
        gl.CreateVertexArrays(1, &pipeline.layout);
        foreach (a; shape.attributes)
        {
            const bytes = a.kind == AttributeKind.bytes4;
            gl.EnableVertexArrayAttrib(pipeline.layout, a.location);
            if (a.kind == AttributeKind.counts4)
                gl.VertexArrayAttribIFormat(pipeline.layout, a.location, 4, unsignedByte, a.offset);
            else
                gl.VertexArrayAttribFormat(pipeline.layout, a.location, bytes ? 4 : 1 + (a.kind - AttributeKind.float1),
                    bytes ? unsignedByte : 0x1406, bytes, a.offset);
            gl.VertexArrayAttribBinding(pipeline.layout, a.location, a.slot);
        }
        foreach (i, slot; shape.slots)
            gl.VertexArrayBindingDivisor(pipeline.layout, cast(uint) i, slot.perInstance);
        return pipeline;
    }

    Target createTarget(uint width, uint height, uint samples)
    {
        Target target;
        target.width = width;
        target.height = height;
        gl.CreateFramebuffers(1, &target.frame);
        gl.CreateRenderbuffers(1, &target.colour);
        gl.CreateRenderbuffers(1, &target.depth);
        gl.NamedRenderbufferStorageMultisample(target.colour, samples, internalFormat(TextureFormat.rgba8), width, height);
        gl.NamedRenderbufferStorageMultisample(target.depth, samples, 0x8CAC, width, height);       // 32 bit floating point
        gl.NamedFramebufferRenderbuffer(target.frame, 0x8CE0, renderbuffer, target.colour);
        gl.NamedFramebufferRenderbuffer(target.frame, 0x8D00, renderbuffer, target.depth);
        if (gl.CheckNamedFramebufferStatus(target.frame, drawFrame) != 0x8CD5)
            throw new Exception("the graphics driver refuses to draw into such a picture");
        return target;
    }

    void destroy(ref Texture texture)
    {
        gl.DeleteTextures(1, &texture.name);
        pictures[] = uint.max;          // another may be given its name, and 0 is no picture
        texture = Texture.init;
    }

    void destroy(ref Target target)
    {
        gl.DeleteFramebuffers(1, &target.frame);
        gl.DeleteRenderbuffers(1, &target.colour);
        gl.DeleteRenderbuffers(1, &target.depth);
        target = Target.init;
    }

    /// Everything drawn from now on goes into this picture, which starts empty.
    void begin(const Target target, float[4] colour)
    {
        static immutable float[1] farthest = [0];
        isKnown = false;
        gl.DepthMask(1);
        gl.ColorMask(1, 1, 1, 1);
        gl.ClearNamedFramebufferfv(target.frame, 0x1800, 0, colour.ptr);
        gl.ClearNamedFramebufferfv(target.frame, 0x1801, 0, farthest.ptr);
        gl.BindFramebuffer(0x8D40, target.frame);
        gl.Viewport(0, 0, target.width, target.height);
    }

    void draw(const Pipeline pipeline, const Draw what)
    in (what.vertices.length == pipeline.slots.length)
    {
        use(pipeline);
        if (pipeline.layout >= held.length)
            held.length = pipeline.layout + 1;
        auto here = &held[pipeline.layout];
        foreach (i, buffer; what.vertices)
            if (i >= 2 || (*here)[i] != buffer.name)
            {
                gl.VertexArrayVertexBuffer(pipeline.layout, cast(uint) i, buffer.name, 0, pipeline.slots[i].stride);
                if (i < 2)
                    (*here)[i] = buffer.name;
            }
        if ((*here)[2] != what.indices.name)
            gl.VertexArrayElementBuffer(pipeline.layout, (*here)[2] = what.indices.name);
        foreach (i, texture; what.textures)
            if (i >= pictures.length || pictures[i] != texture.name)
            {
                gl.BindTextureUnit(cast(uint) i, texture.name);
                if (i < pictures.length)
                    pictures[i] = texture.name;
            }
        gl.DrawElementsInstancedBaseVertexBaseInstance(0x0004, what.indexCount, 0x1405, cast(void*)(size_t(what.firstIndex) * 4),
            what.instances, 0, what.firstInstance);
    }

    /// A triangle that covers the picture. The vertex shader makes its corners from gl_VertexID.
    void drawOverAll(const Pipeline pipeline)
    {
        use(pipeline);
        gl.DrawArrays(0x0004, 0, 3);
    }

    /// Values that all shaders see, as the uniform block with that binding.
    void share(uint binding, Buffer buffer)
    {
        gl.BindBufferBase(0x8A11, binding, buffer.name);
    }

    /// A long list that all shaders see, as the storage block with that binding.
    void shareList(uint binding, Buffer buffer)
    {
        gl.BindBufferBase(0x90D2, binding, buffer.name);
    }

    /// Copies the finished picture into the window.
    void show(const Target target, uint width, uint height)
    {
        gl.BlitNamedFramebuffer(target.frame, 0, 0, 0, target.width, target.height, 0, 0, width, height, 0x4000, nearest);
    }

    /// Four bytes a pixel, the top row first.
    ubyte[] read(const Target target)
    {
        auto plain = createTarget(target.width, target.height, 0);
        scope (exit)
            destroy(plain);
        gl.BlitNamedFramebuffer(target.frame, plain.frame, 0, 0, target.width, target.height, 0, 0, target.width, target.height,
            0x4000, nearest);
        gl.BindFramebuffer(0x8D40, plain.frame);
        const row = size_t(target.width) * 4;
        auto upsideDown = new ubyte[row * target.height];
        gl.ReadPixels(0, 0, target.width, target.height, rgba, unsignedByte, upsideDown.ptr);
        ubyte[] pixels;
        pixels.reserve(upsideDown.length);
        foreach_reverse (y; 0 .. target.height)
            pixels ~= upsideDown[y * row .. (y + 1) * row];
        return pixels;
    }

    /// Copies the finished picture into a texture of the same size, for another picture to show. Its first row is the lowest.
    void copy(const Target target, const Texture into)
    {
        uint frame;
        gl.CreateFramebuffers(1, &frame);
        gl.NamedFramebufferTexture(frame, 0x8CE0, into.name, 0);
        gl.BlitNamedFramebuffer(target.frame, frame, 0, 0, target.width, target.height, 0, 0, target.width, target.height, 0x4000, nearest);
        gl.DeleteFramebuffers(1, &frame);
    }

    private void use(const Pipeline pipeline)
    {
        const all = !isKnown;
        if (!all && pipeline.layout == now.layout)      // each pipeline has a layout of its own
            return;
        gl.UseProgram(pipeline.program);
        gl.BindVertexArray(pipeline.layout);
        if (all || pipeline.twoSided != now.twoSided)
            toggle(0x0B44, !pipeline.twoSided);
        if (all || pipeline.coverage != now.coverage)
            toggle(0x809E, pipeline.coverage);
        if (all || pipeline.depth != now.depth)
        {
            toggle(0x0B71, pipeline.depth != DepthMode.none);
            gl.DepthFunc(pipeline.depth == DepthMode.same ? 0x0202 : 0x0206);       // as near, or nearer too
            gl.DepthMask(pipeline.depth == DepthMode.testAndWrite);
        }
        const seen = !pipeline.unseen;
        if (all || pipeline.unseen != now.unseen)
            gl.ColorMask(seen, seen, seen, seen);
        const isBlended = !all && pipeline.blend == now.blend;
        now.layout = pipeline.layout;
        now.twoSided = pipeline.twoSided;
        now.coverage = pipeline.coverage;
        now.depth = pipeline.depth;
        now.unseen = pipeline.unseen;
        now.blend = pipeline.blend;
        isKnown = true;
        if (isBlended)
            return;
        toggle(0x0BE2, pipeline.blend != BlendMode.none);
        final switch (pipeline.blend)
        {
        case BlendMode.none: break;
        case BlendMode.alpha: gl.BlendFunc(sourceAlpha, 0x0303); break;
        case BlendMode.add: gl.BlendFunc(1, 1); break;
        case BlendMode.addAlpha: gl.BlendFunc(sourceAlpha, 1); break;
        case BlendMode.multiply: gl.BlendFunc(there, 0); break;
        case BlendMode.multiplyTwice: gl.BlendFunc(there, 0x0300); break;
        }
    }

    private void toggle(uint what, bool on)
    {
        if (on)
            gl.Enable(what);
        else
            gl.Disable(what);
    }

    private void sample(Texture texture, const TextureShape shape, bool smaller)
    {
        gl.TextureParameteri(texture.name, 0x2801, smaller ? 0x2703 : 0x2601);
        gl.TextureParameteri(texture.name, 0x2800, 0x2601);
        gl.TextureParameteri(texture.name, 0x2802, shape.repeatU ? repeat : clamp);
        gl.TextureParameteri(texture.name, 0x2803, shape.repeatV ? repeat : clamp);
        if (smaller)
            gl.TextureParameteri(texture.name, 0x84FE, 8);      // sharp at flat angles
    }

    private uint link(const PipelineShape shape)
    {
        const program = gl.CreateProgram();
        foreach (stage, source; [0x8B31: shape.vertexShader, 0x8B30: shape.fragmentShader])
        {
            const shader = gl.CreateShader(stage);
            const text = source.ptr;
            const length = cast(int) source.length;
            gl.ShaderSource(shader, 1, &text, &length);
            gl.CompileShader(shader);
            int good;
            gl.GetShaderiv(shader, 0x8B81, &good);
            if (!good)
            {
                char[4096] log;
                int used;
                gl.GetShaderInfoLog(shader, log.length, &used, log.ptr);
                throw new Exception(shape.name ~ ": " ~ log[0 .. used].idup);
            }
            gl.AttachShader(program, shader);
            gl.DeleteShader(shader);
        }
        gl.LinkProgram(program);
        int good;
        gl.GetProgramiv(program, 0x8B82, &good);
        if (!good)
        {
            char[4096] log;
            int used;
            gl.GetProgramInfoLog(program, log.length, &used, log.ptr);
            throw new Exception(shape.name ~ ": " ~ log[0 .. used].idup);
        }
        return program;
    }
}

private enum : uint
{
    rgba = 0x1908, unsignedByte = 0x1401, renderbuffer = 0x8D41, drawFrame = 0x8CA9, nearest = 0x2600, sourceAlpha = 0x0302, there = 0x0306,
    repeat = 0x2901, clamp = 0x812F,
}

private uint internalFormat(TextureFormat format) pure nothrow @nogc @safe
{
    final switch (format)
    {
    case TextureFormat.rgba8: return 0x8058;
    case TextureFormat.bc1: return 0x83F0;
    case TextureFormat.bc1Cutout: return 0x83F1;
    case TextureFormat.bc2: return 0x83F2;
    case TextureFormat.bc3: return 0x83F3;
    }
}

private int side(uint whole, size_t level) pure nothrow @nogc @safe
{
    const smaller = whole >> level;
    return smaller ? smaller : 1;
}

private extern (System) void remember(uint, uint, uint, uint severity, int length, const(char)* message, const(void)* user) nothrow
{
    enum onlyInformation = 0x826B;
    if (severity != onlyInformation)
        (cast(Gpu) user).messages ~= message[0 .. length].idup;
}
