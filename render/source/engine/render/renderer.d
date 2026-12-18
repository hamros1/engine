/// Draws frames. Holds every model and texture that a frame can name.
module engine.render.renderer;

import engine.assets.model : Blend, Material, Model, TextureSlot, Vertex;
import engine.assets.terrain : alphaSide, cellTriangles, Chunk, TerrainTile;
import engine.assets.texture : PixelFormat, TextureData;
import engine.core.math : length, Mat4, Vec2, Vec3, Vec4;
import engine.gpu.gpu;
import engine.render.plan : Plan, Shape, View;
import engine.scene.flat : DrawList;
import engine.scene.frame : AssetId, Frame, GroundMark;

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

private struct FlatData
{
    Vec4 place, part, colour;
    Vec2 look;
}

private struct GroundVertex
{
    Vec3 position, normal;
    Vec2 cell;
    float chunk;
}

private struct MarkVertex
{
    Vec3 position, where;
    Vec4 colour;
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
    private Pipeline[2] flat;               /// paint and light
    private Buffer flats, corners;
    private FlatData[] flatData;
    private Plan plan;
    private Target target;
    private uint samples;

    private Buffer groundVertices, groundIndices;
    private Pipeline mark;
    private Buffer markVertices, markIndices;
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

        PipelineShape markShape = {name: "mark", depth: DepthMode.test, twoSided: true, blend: BlendMode.addAlpha};
        markShape.vertexShader = import("shared.glsl") ~ import("mark.vert");
        markShape.fragmentShader = import("shared.glsl") ~ import("mark.frag");
        markShape.slots = [VertexSlot(MarkVertex.sizeof)];
        markShape.attributes = [
            Attribute(0, 0, AttributeKind.float3, MarkVertex.position.offsetof),
            Attribute(1, 0, AttributeKind.float3, MarkVertex.where.offsetof),
            Attribute(2, 0, AttributeKind.float4, MarkVertex.colour.offsetof),
        ];
        mark = gpu.createPipeline(markShape);
        markVertices = gpu.createChangingBuffer();
        markIndices = gpu.createChangingBuffer();

        flats = gpu.createChangingBuffer();
        const uint[6] twoTriangles = [0, 1, 2, 2, 1, 3];
        corners = gpu.createBuffer(twoTriangles);
        foreach (i, blend; [BlendMode.alpha, BlendMode.addAlpha])
        {
            PipelineShape flatShape = {name: "flat", depth: DepthMode.none, twoSided: true, blend: blend};
            flatShape.vertexShader = import("flat.vert");
            flatShape.fragmentShader = import("flat.frag");
            flatShape.slots = [VertexSlot(FlatData.sizeof, true)];
            flatShape.attributes = [
                Attribute(0, 0, AttributeKind.float4, FlatData.place.offsetof),
                Attribute(1, 0, AttributeKind.float4, FlatData.part.offsetof),
                Attribute(2, 0, AttributeKind.float4, FlatData.colour.offsetof),
                Attribute(3, 0, AttributeKind.float2, FlatData.look.offsetof),
            ];
            flat[i] = gpu.createPipeline(flatShape);
        }
    }

    void add(AssetId id, const TextureData data, bool repeatU, bool repeatV)
    {
        TextureShape shape = {format: formatOf(data.format), width: data.width, height: data.height, repeatU: repeatU, repeatV: repeatV};
        if (auto old = id in textures)
            gpu.destroy(*old);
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
                drawMarks(frame);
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
        {
            drawFar(view);
            drawMarks(frame);
        }
        return target;
    }

    /// Draws this over the picture of the last frame, in its order. Neighbours with the same picture go together.
    void drawOver(const DrawList list)
    {
        if (list.quads.length == 0)
            return;
        flatData.length = list.quads.length;
        const x = 2.0f / target.width, y = 2.0f / target.height;
        foreach (i, ref quad; list.quads)
            flatData[i] = FlatData(Vec4(quad.place.x * x - 1, 1 - quad.place.y * y, quad.place.z * x - 1, 1 - quad.place.w * y), quad.part,
                quad.colour, Vec2(quad.picture.value != 0, quad.sweep));
        gpu.replace(flats, flatData);
        for (size_t first = 0, next; first < list.quads.length; first = next)
        {
            const quad = list.quads[first];
            next = first + 1;
            while (next < list.quads.length && list.quads[next].picture == quad.picture && list.quads[next].adds == quad.adds)
                next++;
            const picture = quad.picture in textures;
            if (quad.picture.value && !picture)
                continue;
            Draw what = {indices: corners, indexCount: 6, instances: cast(uint)(next - first), firstInstance: cast(uint) first};
            what.vertices = (&flats)[0 .. 1];
            if (picture)
                what.textures = picture[0 .. 1];
            gpu.draw(flat[quad.adds], what);
            draws++;
        }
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

    private void drawMarks(const Frame frame)
    {
        MarkVertex[] vertices;
        foreach (ref one; frame.marks)
            vertices ~= verticesOf(one, frame.camera.position);
        if (vertices.length == 0)
            return;
        auto indices = new uint[vertices.length];
        foreach (i, ref index; indices)
            index = cast(uint) i;
        gpu.replace(markVertices, vertices);
        gpu.replace(markIndices, indices);
        uint first;
        foreach (ref one; frame.marks)
        {
            const count = cast(uint) one.corners.length;
            if (const picture = one.picture in textures)
                if (count)
                {
                    Draw what = {indices: markIndices, firstIndex: first, indexCount: count};
                    what.vertices = (&markVertices)[0 .. 1];
                    what.textures = picture[0 .. 1];
                    gpu.draw(mark, what);
                    draws++;
                }
            first += count;
        }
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

/// Where each corner lies in the picture: right and down as the camera sees it, and how high.
private MarkVertex[] verticesOf(const ref GroundMark mark, Vec3 eye) pure @safe
{
    import engine.core.math : normalized;

    const way = mark.centre - eye;
    const away = way.x == 0 && way.y == 0 ? Vec3(1, 0, 0) : normalized(Vec3(way.x, way.y, 0)), right = Vec3(away.y, -away.x, 0);
    const size = 2 * mark.radius;
    auto vertices = new MarkVertex[mark.corners.length];
    foreach (i, corner; mark.corners)
    {
        const from = corner - mark.centre;
        vertices[i] = MarkVertex(corner, Vec3(0.5f + (from.x * right.x + from.y * right.y) / size, 0.5f - (from.x * away.x + from.y * away.y) / size,
            0.5f + from.z / size), mark.colour);
    }
    return vertices;
}

@safe unittest // seen from the south: east is right in the picture, north is up, and the ground lies at half the height
{
    import std.math : abs;

    const GroundMark mark = {corners: [Vec3(2, 0, 5), Vec3(0, 2, 5), Vec3(0, 0, 6)], centre: Vec3(0, 0, 5), radius: 2};
    const found = verticesOf(mark, Vec3(0, -10, 8));
    static bool near(Vec3 a, Vec3 b) @safe
    {
        return abs(a.x - b.x) < 1e-6 && abs(a.y - b.y) < 1e-6 && abs(a.z - b.z) < 1e-6;
    }
    assert(near(found[0].where, Vec3(1, 0.5, 0.5)) && near(found[1].where, Vec3(0.5, 0, 0.5)) && near(found[2].where, Vec3(0.5, 0.5, 0.75)));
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
