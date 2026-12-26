/// Draws frames. Holds every model and texture that a frame can name.
module engine.render.renderer;

import engine.assets.model : Blend, Material, Model, TextureSlot, Vertex;
import engine.assets.terrain : alphaSide, TerrainTile;
import engine.assets.texture : PixelFormat, TextureData;
import engine.core.math : Mat4, Vec2, Vec3, Vec4;
import engine.gpu.gpu;
import engine.render.ground;
import engine.render.effects : Effects;
import engine.render.meanings : blendOf, formatOf;
import engine.render.modelshape;
import engine.render.plan : Batch, movesBy, Plan, Shape, View;
import engine.render.shades : Shades;
import engine.render.sharing : sharedOf;
import engine.scene.flat : DrawList, FlatVertex, Quad;
import engine.scene.frame : AssetId, Frame, GroundMark;

private struct FlatData
{
    Vec4 place, part, colour, far;
    Vec2 look;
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
    private Pipeline ground, sky, ink, lines;
    private Buffer shared_, instances, bones;
    private InstanceData[] instanceData;
    private Vec4[3][] boneData;
    private MarkVertex[] markCorners;
    private uint[] markOrder;               /// 0, 1, 2 and so on
    private float[] firstBones;             /// by instance of the frame; -1 without bones
    private Pipeline[2] flat;               /// paint and light
    private Buffer flats, corners;
    private FlatData[] flatData;
    private Pipeline shapes;
    private Buffer shapeVertices, shapeIndices;
    private FlatVertex[] shapeData;
    private uint[] shapeOrder;
    private Plan plan;
    private Effects effects;
    private Shades shades;
    private Target target;
    private Target aside;                   /// for the picture of a portrait
    private uint[2] asideSize;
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
        shape.vertexShader = import("shared.glsl") ~ import("styles.glsl") ~ import("cut.glsl") ~ import("ground.vert");
        shape.fragmentShader = import("shared.glsl") ~ import("styles.glsl") ~ import("cut.glsl") ~ import("realms.glsl") ~ import("light.glsl") ~ import("ground.frag");
        shape.attributes = [
            Attribute(0, 0, AttributeKind.float3, GroundVertex.position.offsetof),
            Attribute(1, 0, AttributeKind.float3, GroundVertex.normal.offsetof),
            Attribute(2, 0, AttributeKind.float2, GroundVertex.cell.offsetof),
            Attribute(3, 0, AttributeKind.float1, GroundVertex.chunk.offsetof),
        ];
        ground = gpu.createPipeline(shape);

        PipelineShape skyShape = {name: "sky", depth: DepthMode.test, twoSided: true};
        skyShape.vertexShader = import("shared.glsl") ~ import("sky.vert");
        skyShape.fragmentShader = import("shared.glsl") ~ import("styles.glsl") ~ import("cut.glsl") ~ import("realms.glsl") ~ import("behind.glsl") ~ import("sky.frag");
        sky = gpu.createPipeline(skyShape);
        skyShape.name = "lines";
        skyShape.depth = DepthMode.none;
        skyShape.blend = BlendMode.alpha;
        skyShape.fragmentShader = import("shared.glsl") ~ import("lines.frag");
        lines = gpu.createPipeline(skyShape);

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

        PipelineShape inkShape = {name: "ink", twoSided: true};
        inkShape.vertexShader = import("shared.glsl") ~ import("styles.glsl") ~ import("cut.glsl") ~ "#define INK\n" ~ import("model.vert") ~ import("ink.glsl");
        inkShape.fragmentShader = import("shared.glsl") ~ import("styles.glsl") ~ import("cut.glsl") ~ import("light.glsl") ~ import("ink.frag");
        ink = gpu.createPipeline(ofModels(inkShape));
        shades = Shades(gpu, ofModels(PipelineShape("shade", modelVertex, modelFragment)), ofModels(inkShape));

        effects = Effects(gpu);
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
                Attribute(4, 0, AttributeKind.float4, FlatData.far.offsetof),
            ];
            flat[i] = gpu.createPipeline(flatShape);
        }
        PipelineShape free = {name: "shape", depth: DepthMode.none, twoSided: true, blend: BlendMode.alpha};
        free.vertexShader = import("shape.vert");
        free.fragmentShader = import("shape.frag");
        free.slots = [VertexSlot(FlatVertex.sizeof)];
        free.attributes = [
            Attribute(0, 0, AttributeKind.float2, FlatVertex.place.offsetof),
            Attribute(1, 0, AttributeKind.float4, FlatVertex.colour.offsetof),
        ];
        shapes = gpu.createPipeline(free);
        shapeVertices = gpu.createChangingBuffer();
        shapeIndices = gpu.createChangingBuffer();
    }

    void add(AssetId id, const TextureData data, bool repeatU, bool repeatV)
    {
        TextureShape shape = {format: formatOf(data.format), width: data.width, height: data.height, repeatU: repeatU, repeatV: repeatV};
        if (auto old = id in textures)
            gpu.destroy(*old);
        textures[id] = gpu.createTexture(shape, data.levels);
    }

    bool holds(AssetId id) const { return id in models || id in textures; }

    /// The pictures are those that the model names itself, one for each of its textures. With leaves, what is cut out are cards in any order, and further away
    /// than so many yards fewer of them are drawn.
    void add(AssetId id, const Model model, const(AssetId)[] pictures, float leaves = 0)
    in (pictures.length == model.textures.length)
    {
        if (model.indices.length == 0)
            return;
        Held held;
        held.vertices = gpu.createBuffer(model.vertices);
        held.indices = gpu.createBuffer(model.indices);
        held.shape = Shape(model.parts, model.textures, pictures);
        held.shape.leaves = leaves;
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
        fit(target, width, height);
        paint(target, frame);
        return target;
    }

    /// Draws into a texture with this name, which the interface can show. Its first row is the lowest.
    void portrait(AssetId name, const Frame frame, uint width, uint height)
    in (width && height)
    {
        fit(aside, width, height);
        if (name !in textures || asideSize != [width, height])
        {
            asideSize = [width, height];
            add(name, TextureData(PixelFormat.rgba8, width, height, [new ubyte[size_t(width) * height * 4]]), false, false);
        }
        paint(aside, frame);
        gpu.copy(aside, textures[name]);
    }

    private void fit(ref Target target, uint width, uint height)
    {
        if (target.width == width && target.height == height)
            return;
        if (target.width)
            gpu.destroy(target);
        target = gpu.createTarget(width, height, samples);
    }

    private void paint(const Target target, const Frame frame)
    {
        const width = target.width, height = target.height;
        auto values = sharedOf(frame, float(width) / height);
        const view = View(values.projection);
        plan.make(frame, view, id => id in models ? &models[id].shape : null);
        fillBones(frame);
        fillInstances(frame);

        const behind = frame.alone ? frame.sky.bands[$ - 1] : Vec3.init;
        gpu.begin(target, [behind.x, behind.y, behind.z, 1]);
        gpu.share(0, shared_);
        gpu.shareList(1, bones);
        draws = 0;
        // A world cut in two is drawn once for each half.
        static immutable float[1] whole = [0];
        static immutable float[2] cut = [1, -1];
        foreach (half; frame.cut.open > 0 ? cut[] : whole[])
        {
            values.cutAlong.w = half;
            gpu.replace(shared_, (&values)[0 .. 1]);
            foreach (ref batch; plan.batches)
                if (batch.material.blend <= Blend.cutout && !batch.shade)
                    drawBatch(batch, frame);
            if (!frame.alone)
                drawGround(view, movesBy(frame));
        }
        if (frame.cut.open > 0)
        {
            values.cutAlong.w = 0;
            gpu.replace(shared_, (&values)[0 .. 1]);
        }
        if (!frame.alone)
        {
            gpu.drawOverAll(sky);
            draws++;
        }
        drawMarks(frame);
        foreach (ref batch; plan.batches)
            if (batch.material.blend > Blend.cutout)
                drawBatch(batch, frame);
        Draw[] seenThrough;
        foreach (ref batch; plan.batches)
            if (batch.shade && !frame.black && batch.picture in textures)
                seenThrough ~= drawOf(batch);
        draws += shades.draw(gpu, seenThrough);
        if (frame.effects.length)
        {
            effects.draw(gpu, frame.effects);
            draws++;
        }
        if (frame.lines > 0)
        {
            gpu.drawOverAll(lines);
            draws++;
        }
    }

    /// Draws this over the picture of the last frame, in its order. Neighbours with the same picture go together.
    void drawOver(const DrawList list)
    {
        const x = 2.0f / target.width, y = 2.0f / target.height;
        if (list.triangles.length)
        {
            const many = list.triangles.length;
            reach(shapeData, many);
            foreach (i; shapeOrder.length .. shapeData.length)
                shapeOrder ~= cast(uint) i;
            foreach (i, ref corner; list.triangles)
            {
                auto here = &shapeData[i];          // number by number, see normalized in core.math
                here.place.x = corner.place.x * x - 1;
                here.place.y = 1 - corner.place.y * y;
                static foreach (n; 0 .. 4)
                    here.colour.tupleof[n] = corner.colour.tupleof[n];
            }
            gpu.replace(shapeVertices, shapeData[0 .. many]);
            gpu.replace(shapeIndices, shapeOrder[0 .. many]);
        }
        if (list.quads.length)
        {
            reach(flatData, list.quads.length);
            foreach (i, ref quad; list.quads)
            {
                auto here = &flatData[i];
                here.place.x = quad.place.x * x - 1;
                here.place.y = 1 - quad.place.y * y;
                here.place.z = quad.place.z * x - 1;
                here.place.w = 1 - quad.place.w * y;
                static foreach (n; 0 .. 4)
                {
                    here.part.tupleof[n] = quad.part.tupleof[n];
                    here.colour.tupleof[n] = quad.colour.tupleof[n];
                    here.far.tupleof[n] = quad.fades ? quad.far.tupleof[n] : quad.colour.tupleof[n];
                }
                here.look.x = quad.picture.value != 0;
                here.look.y = quad.sweep;
            }
            gpu.replace(flats, flatData[0 .. list.quads.length]);
        }
        size_t shapesDrawn, quadsDrawn;
        foreach (end; list.ends)
        {
            drawShapes(shapesDrawn, end[0]);
            drawQuads(list.quads, quadsDrawn, end[1]);
            shapesDrawn = end[0];
            quadsDrawn = end[1];
        }
    }

    private void drawShapes(size_t from, size_t to)
    {
        if (from == to)
            return;
        Draw what = {indices: shapeIndices, firstIndex: cast(uint) from, indexCount: cast(uint)(to - from)};
        what.vertices = (&shapeVertices)[0 .. 1];
        gpu.draw(shapes, what);
        draws++;
    }

    private void drawQuads(const Quad[] quads, size_t from, size_t to)
    {
        for (size_t first = from, next; first < to; first = next)
        {
            const quad = quads[first];
            next = first + 1;
            while (next < to && quads[next].picture == quad.picture && quads[next].adds == quad.adds)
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

    private void drawBatch(const ref Batch batch, const ref Frame frame)
    {
        if (batch.picture !in textures)
            return;
        const what = drawOf(batch);
        gpu.draw(pipelineFor(batch.material, batch.leaves > 0), what);
        draws++;
        if (frame.sky.ink > 0 && batch.material.blend == Blend.opaque && !batch.material.unlit)
        {
            gpu.draw(ink, what);
            draws++;
        }
    }

    private Draw drawOf(const ref Batch batch)
    {
        const held = batch.model in models;
        Draw what = {indices: held.indices, instances: batch.count, firstInstance: batch.first};
        what.vertices = [held.vertices, instances];
        what.firstIndex = held.shape.parts[batch.part].firstIndex;
        what.indexCount = held.shape.parts[batch.part].indexCount;
        if (batch.leaves > 0)
            what.indexCount = cast(uint)(what.indexCount / 6 * batch.leaves + 0.5f) * 6;
        what.textures = (batch.picture in textures)[0 .. 1];
        return what;
    }

    private void drawGround(const View view, float moves)
    {
        foreach (ref piece; pieces)
            if (view.sees(piece.centre, piece.radius + moves))
            {
                Draw what = {indices: groundIndices, firstIndex: piece.firstIndex, indexCount: piece.indexCount};
                what.vertices = (&groundVertices)[0 .. 1];
                what.textures = piece.textures[];
                gpu.draw(ground, what);
                draws++;
            }
    }

    private void drawMarks(const Frame frame)
    {
        fill(markCorners, frame.marks, frame.camera.position);
        if (markCorners.length == 0)
            return;
        while (markOrder.length < markCorners.length)
            markOrder ~= cast(uint) markOrder.length;
        gpu.replace(markVertices, markCorners);
        gpu.replace(markIndices, markOrder[0 .. markCorners.length]);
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

    private void fillBones(const Frame frame)
    {
        reach(firstBones, frame.instances.length);
        size_t used;
        foreach (i, ref instance; frame.instances)
        {
            firstBones[i] = instance.bones.length ? cast(float) used : -1;
            reach(boneData, used + instance.bones.length);
            foreach (ref bone; instance.bones)
                putRows(boneData[used++], bone);
        }
        if (used)
            gpu.replace(bones, boneData[0 .. used]);
    }

    private void fillInstances(const Frame frame)
    {
        reach(instanceData, plan.order.length);
        foreach (ref batch; plan.batches)
            foreach (i; batch.first .. batch.first + batch.count)
            {
                const number = plan.order[i];
                const from = &frame.instances[number];
                auto here = &instanceData[i];
                putRows(here.rows, from.place);
                const blend = batch.material.blend;
                const least = batch.leaves > 0 ? 0.75f - 0.25f * batch.leaves : blend == Blend.cutout ? 224.0f / 255 : blend == Blend.opaque ? 0 : 1.0f / 255;
                const thin = !batch.shade && (from.pale || from.thin > 0);
                here.look.x = batch.material.unlit + 2 * from.white + 4 * from.veiled + 8 * from.person + 16 * batch.material.shines + 32 * batch.shade
                    + 64 * thin + 128 * from.givesWay + 256 * from.cutOpen + 512 * from.onlyBehind;
                here.look.y = batch.material.noFog;
                here.look.z = least;
                here.look.w = firstBones[number];
                if (thin)
                {
                    here.echo.x = from.pale;
                    here.echo.y = here.echo.z = 0;
                    here.echo.w = 1 - from.thin;
                }
                else
                    here.echo = batch.shade ? from.shade : from.echo;
                here.dye = from.dye;
                here.dyedTo = from.dyedTo;
            }
        if (plan.order.length)
            gpu.replace(instances, instanceData[0 .. plan.order.length]);
    }

    private Pipeline pipelineFor(const Material material, bool leaves)
    {
        const key = material.blend | material.twoSided << 8 | material.noDepthTest << 9 | material.noDepthWrite << 10 | leaves << 11;
        if (auto found = key in pipelines)
            return *found;
        PipelineShape shape = {name: "model", twoSided: material.twoSided, blend: blendOf(material.blend), coverage: leaves};
        shape.depth = material.noDepthTest ? DepthMode.none
            : material.noDepthWrite || material.blend > Blend.cutout ? DepthMode.test : DepthMode.testAndWrite;
        shape.vertexShader = modelVertex;
        shape.fragmentShader = modelFragment;
        return pipelines[key] = gpu.createPipeline(ofModels(shape));
    }
}
