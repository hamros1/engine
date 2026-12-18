/// Draws frames. Holds every model and texture that a frame can name.
module engine.render.renderer;

import engine.assets.model : Blend, Material, Model, TextureSlot, Vertex;
import engine.assets.terrain : alphaSide, cellTriangles, Chunk, TerrainTile;
import engine.assets.texture : PixelFormat, TextureData;
import engine.core.math : length, Mat4, Vec2, Vec3, Vec4;
import engine.gpu.gpu;
import engine.render.plan : Plan, Shape, View;
import engine.scene.frame : AssetId, Frame;

/// The same block as in shared.glsl.
private struct Shared
{
    Mat4 projection;
    Vec4 eye, towardsSun, sun, ambient, fog;
    Vec4[6] bands;
    Vec4 forward, right, up;
}

private struct InstanceData
{
    Vec4[3] rows;
    Vec4 look;
}

private struct GroundVertex
{
    Vec3 position, normal;
    Vec2 cell;
    float chunk;
}

private struct GroundPiece
{
    Vec3 centre;
    float radius;
    uint firstIndex, indexCount;
    Texture[5] textures;
}

final class Renderer
{
    private static struct Held
    {
        Shape shape;
        Buffer vertices, indices;
    }

    private Gpu gpu;
    private Held[AssetId] models;
    private Texture[AssetId] textures;
    private Pipeline[uint] pipelines;       /// by how a material is drawn
    private Pipeline ground, sky;
    private Buffer shared_, instances, bones;
    private InstanceData[] instanceData;
    private Vec4[3][] boneData;
    private float[] firstBones;             /// by instance of the frame; -1 without bones
    private Plan plan;
    private Target target;
    private uint samples;

    private Buffer groundVertices, groundIndices;
    private GroundPiece[] pieces;

    /// How many draws the last frame took.
    uint draws;

    this(Gpu gpu, uint samples)
    {
        this.gpu = gpu;
        this.samples = samples;
        shared_ = gpu.createChangingBuffer();
        instances = gpu.createChangingBuffer();
        bones = gpu.createChangingBuffer();

        PipelineShape shape = {name: "ground", slots: [VertexSlot(GroundVertex.sizeof)]};
        shape.vertexShader = import("shared.glsl") ~ import("ground.vert");
        shape.fragmentShader = import("shared.glsl") ~ import("light.glsl") ~ import("ground.frag");
        shape.attributes = [
            Attribute(0, 0, AttributeKind.float3, GroundVertex.position.offsetof),
            Attribute(1, 0, AttributeKind.float3, GroundVertex.normal.offsetof),
            Attribute(2, 0, AttributeKind.float2, GroundVertex.cell.offsetof),
            Attribute(3, 0, AttributeKind.float1, GroundVertex.chunk.offsetof),
        ];
        ground = gpu.createPipeline(shape);

        PipelineShape skyShape = {name: "sky", depth: DepthMode.test, twoSided: true};
        skyShape.vertexShader = import("shared.glsl") ~ import("sky.vert");
        skyShape.fragmentShader = import("shared.glsl") ~ import("sky.frag");
        sky = gpu.createPipeline(skyShape);
    }

    void add(AssetId id, const TextureData data, bool repeatU, bool repeatV)
    {
        TextureShape shape = {format: formatOf(data.format), width: data.width, height: data.height, repeatU: repeatU, repeatV: repeatV};
        textures[id] = gpu.createTexture(shape, data.levels);
    }

    /// The pictures are those that the model names itself, one for each of its textures.
    void add(AssetId id, const Model model, const(AssetId)[] pictures)
    in (pictures.length == model.textures.length)
    {
        if (model.indices.length == 0)
            return;
        Held held;
        held.vertices = gpu.createBuffer(model.vertices);
        held.indices = gpu.createBuffer(model.indices);
        held.shape = Shape(model.parts, model.textures, pictures);
        boundsOf(model.vertices, held.shape.centre, held.shape.radius);
        models[id] = held;
    }

    void setGround(const(TerrainTile)[] tiles, scope AssetId delegate(string path) name)
    {
        GroundVertex[] vertices;
        uint[] indices;
        ubyte[] amounts;
        pieces = null;
        foreach (tile; tiles)
            foreach (ref chunk; tile.chunks)
                if (chunk.layers.length > 0)
                {
                    pieces ~= addChunk(chunk, cast(uint) pieces.length, vertices, indices);
                    amounts ~= mixed(chunk);
                    foreach (i; 0 .. 4)
                    {
                        const layer = chunk.layers[i < chunk.layers.length ? i : 0];
                        if (auto found = name(tile.textures[layer.texture]) in textures)
                            pieces[$ - 1].textures[i] = *found;
                    }
                }
        if (pieces.length == 0)
            return;
        const all = gpu.createTextureArray(alphaSide, alphaSide, cast(uint) pieces.length, amounts);
        foreach (ref piece; pieces)
            piece.textures[4] = all;
        groundVertices = gpu.createBuffer(vertices);
        groundIndices = gpu.createBuffer(indices);
    }

    /// The finished picture stays in the target until the next frame.
    const(Target) draw(const Frame frame, uint width, uint height)
    {
        if (target.width != width || target.height != height)
        {
            if (target.width)
                gpu.destroy(target);
            target = gpu.createTarget(width, height, samples);
        }
        const projection = share(frame, float(width) / height);
        const view = View(projection);
        plan.make(frame, view, id => id in models ? &models[id].shape : null);
        fillBones(frame);
        fillInstances(frame);

        gpu.begin(target, [0, 0, 0, 1]);
        gpu.share(0, shared_);
        gpu.shareList(1, bones);
        draws = 0;
        bool skyDrawn;
        foreach (ref batch; plan.batches)
        {
            if (batch.material.blend > Blend.cutout && !skyDrawn)
            {
                drawFar(view);
                skyDrawn = true;
            }
            const held = batch.model in models;
            const picture = batch.picture in textures;
            if (!picture)
                continue;
            Draw what = {indices: held.indices, instances: batch.count, firstInstance: batch.first};
            what.vertices = [held.vertices, instances];
            what.firstIndex = held.shape.parts[batch.part].firstIndex;
            what.indexCount = held.shape.parts[batch.part].indexCount;
            what.textures = picture[0 .. 1];
            gpu.draw(pipelineFor(batch.material), what);
            draws++;
        }
        if (!skyDrawn)
            drawFar(view);
        return target;
    }

    private void drawFar(const View view)
    {
        foreach (ref piece; pieces)
            if (view.sees(piece.centre, piece.radius))
            {
                Draw what = {indices: groundIndices, firstIndex: piece.firstIndex, indexCount: piece.indexCount};
                what.vertices = (&groundVertices)[0 .. 1];
                what.textures = piece.textures[];
                gpu.draw(ground, what);
                draws++;
            }
        gpu.drawOverAll(sky);
        draws++;
    }

    private Mat4 share(const Frame frame, float aspect)
    {
        import std.math : tan;

        static Vec4 wide(Vec3 v, float w = 0)
        {
            return Vec4(v.x, v.y, v.z, w);
        }
        const tall = tan(frame.camera.height(aspect) / 2);
        Shared values;
        values.projection = frame.camera.projection(aspect);
        values.eye = wide(frame.camera.position);
        values.towardsSun = wide(frame.sky.towardsSun);
        values.sun = wide(frame.sky.sun);
        values.ambient = wide(frame.sky.ambient);
        values.fog = Vec4(frame.sky.fogStart, frame.sky.fogEnd, 0, 0);
        foreach (i, band; frame.sky.bands)
            values.bands[i] = wide(band);
        values.forward = wide(frame.camera.forward);
        values.right = wide(frame.camera.right * (tall * aspect));
        values.up = wide(frame.camera.up * tall);
        gpu.replace(shared_, (&values)[0 .. 1]);
        return values.projection;
    }

    private void fillBones(const Frame frame)
    {
        boneData.length = 0;
        boneData.assumeSafeAppend;
        firstBones.length = frame.instances.length;
        foreach (i, ref instance; frame.instances)
        {
            firstBones[i] = instance.bones.length ? cast(float) boneData.length : -1;
            foreach (ref bone; instance.bones)
                boneData ~= rowsOf(bone);
        }
        if (boneData.length)
            gpu.replace(bones, boneData);
    }

    private void fillInstances(const Frame frame)
    {
        instanceData.length = plan.order.length;
        foreach (ref batch; plan.batches)
            foreach (i; batch.first .. batch.first + batch.count)
            {
                const number = plan.order[i];
                instanceData[i].rows = rowsOf(frame.instances[number].place);
                const blend = batch.material.blend;
                const least = blend == Blend.cutout ? 224.0f / 255 : blend == Blend.opaque ? 0 : 1.0f / 255;
                instanceData[i].look = Vec4(batch.material.unlit, batch.material.noFog, least, firstBones[number]);
            }
        if (instanceData.length)
            gpu.replace(instances, instanceData);
    }

    private Pipeline pipelineFor(const Material material)
    {
        const key = material.blend | material.twoSided << 8 | material.noDepthTest << 9 | material.noDepthWrite << 10;
        if (auto found = key in pipelines)
            return *found;
        PipelineShape shape = {name: "model", twoSided: material.twoSided, blend: blendOf(material.blend)};
        shape.depth = material.noDepthTest ? DepthMode.none
            : material.noDepthWrite || material.blend > Blend.cutout ? DepthMode.test : DepthMode.testAndWrite;
        shape.vertexShader = import("shared.glsl") ~ import("model.vert");
        shape.fragmentShader = import("shared.glsl") ~ import("light.glsl") ~ import("model.frag");
        shape.slots = [VertexSlot(Vertex.sizeof), VertexSlot(InstanceData.sizeof, true)];
        shape.attributes = [
            Attribute(0, 0, AttributeKind.float3, Vertex.position.offsetof),
            Attribute(1, 0, AttributeKind.float3, Vertex.normal.offsetof),
            Attribute(2, 0, AttributeKind.float2, Vertex.uv.offsetof),
            Attribute(3, 1, AttributeKind.float4, 0),
            Attribute(4, 1, AttributeKind.float4, 16),
            Attribute(5, 1, AttributeKind.float4, 32),
            Attribute(6, 1, AttributeKind.float4, InstanceData.look.offsetof),
            Attribute(7, 0, AttributeKind.counts4, Vertex.bones.offsetof),
            Attribute(8, 0, AttributeKind.bytes4, Vertex.weights.offsetof),
        ];
        return pipelines[key] = gpu.createPipeline(shape);
    }
}

private Vec4[3] rowsOf(const ref Mat4 m) pure nothrow @nogc @safe
{
    Vec4[3] rows;
    foreach (row; 0 .. 3)
        rows[row] = Vec4(m.at(row, 0), m.at(row, 1), m.at(row, 2), m.at(row, 3));
    return rows;
}

private GroundPiece addChunk(const ref Chunk chunk, uint number, ref GroundVertex[] vertices, ref uint[] indices)
{
    const base = cast(uint) vertices.length;
    GroundPiece piece;
    piece.firstIndex = cast(uint) indices.length;
    Vec3 low = chunk.point(0), high = low;
    foreach (i, normal; chunk.normals)
    {
        const row = i / 17, rest = i % 17, inner = rest >= 9;
        const cell = Vec2(inner ? rest - 9 + 0.5f : rest, row + (inner ? 0.5f : 0));
        const point = chunk.point(cast(int) i);
        low = least(low, point);
        high = most(high, point);
        vertices ~= GroundVertex(point, normal, cell, number);
    }
    foreach (row; 0 .. 8)
        foreach (column; 0 .. 8)
            if (!chunk.isHole(row, column))
                foreach (point; cellTriangles(row, column))
                    indices ~= base + point;
    piece.indexCount = cast(uint) indices.length - piece.firstIndex;
    piece.centre = (low + high) / 2;
    piece.radius = length(high - low) / 2;
    return piece;
}

/// The amounts of the second, third and fourth layer as red, green and blue.
private ubyte[] mixed(const ref Chunk chunk) pure @safe
{
    auto pixels = new ubyte[alphaSide * alphaSide * 4];
    foreach (i, layer; chunk.layers)
        foreach (at, amount; layer.alpha)
            if (i > 0)
                pixels[at * 4 + i - 1] = amount;
    return pixels;
}

private void boundsOf(const(Vertex)[] vertices, out Vec3 centre, out float radius)
{
    Vec3 low = vertices[0].position, high = low;
    foreach (ref vertex; vertices)
    {
        low = least(low, vertex.position);
        high = most(high, vertex.position);
    }
    centre = (low + high) / 2;
    radius = length(high - low) / 2;
}

private Vec3 least(Vec3 a, Vec3 b) pure nothrow @nogc @safe
{
    import std.algorithm : min;

    return Vec3(min(a.x, b.x), min(a.y, b.y), min(a.z, b.z));
}

private Vec3 most(Vec3 a, Vec3 b) pure nothrow @nogc @safe
{
    import std.algorithm : max;

    return Vec3(max(a.x, b.x), max(a.y, b.y), max(a.z, b.z));
}

private TextureFormat formatOf(PixelFormat format) pure nothrow @nogc @safe
{
    final switch (format)
    {
    case PixelFormat.rgba8: return TextureFormat.rgba8;
    case PixelFormat.bc1: return TextureFormat.bc1;
    case PixelFormat.bc1Cutout: return TextureFormat.bc1Cutout;
    case PixelFormat.bc2: return TextureFormat.bc2;
    case PixelFormat.bc3: return TextureFormat.bc3;
    }
}

private BlendMode blendOf(Blend blend) pure nothrow @nogc @safe
{
    final switch (blend)
    {
    case Blend.opaque:
    case Blend.cutout: return BlendMode.none;
    case Blend.alpha: return BlendMode.alpha;
    case Blend.add: return BlendMode.add;
    case Blend.addAlpha: return BlendMode.addAlpha;
    case Blend.multiply: return BlendMode.multiply;
    case Blend.multiplyTwice: return BlendMode.multiplyTwice;
    }
}

unittest // a chunk becomes 256 triangles less its holes, and its box is known
{
    import std.math : isClose;

    Chunk chunk;
    chunk.corner = Vec3(100, 50, 10);
    chunk.heights[] = 0;
    chunk.heights[0] = 4;
    chunk.holes = 1;
    GroundVertex[] vertices;
    uint[] indices;
    const piece = addChunk(chunk, 7, vertices, indices);
    assert(vertices.length == 145 && piece.indexCount == (256 - 16) * 3);
    assert(vertices[144].cell == Vec2(8, 8) && vertices[9].cell == Vec2(0.5, 0.5) && vertices[3].chunk == 7);
    assert(isClose(piece.centre.x, 100 - 50.0 / 3) && piece.centre.z == 12);
}
