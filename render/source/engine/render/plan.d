/// Decides what is drawn and in which order. Knows no graphics card, so it can be tested without one.
module engine.render.plan;

import engine.assets.model : Blend, Material, Part, TextureSlot, TextureUse;
import engine.core.math : dot, length, lengthSquared, Mat4, Vec3;
import engine.scene.frame : AssetId, Frame, Instance;

/// What the plan needs to know of a model.
struct Shape
{
    const(Part)[] parts;
    const(TextureUse)[] textures;
    const(AssetId)[] pictures;      /// one for each texture; only those that the model names itself
    Vec3 centre;
    float radius = 0;
    float leaves = 0;               /// above 0: what is cut out are the cards of a crown, and all of them are drawn up to so many yards away
}

/// The same part of the same model with the same picture, once or many times.
struct Batch
{
    AssetId model, picture;
    uint part;
    Material material;
    uint first, count;              /// in Plan.order
    float leaves = 0;               /// of a crown: how much of its cards is drawn, for the nearest of all of its kind, seen or not
    float away = 0;                 /// to the far side of the nearest of them: what is large reaches behind what is small
    bool shade;                     /// drawn after everything solid, and seen through
}

/// The half spaces whose common part is what the camera sees. Not cut off near or far.
struct View
{
    private Vec3[4] normals;
    private float[4] offsets;

pure nothrow @nogc @safe:

    this(const Mat4 projection)
    {
        foreach (i; 0 .. 4)
        {
            const row = i / 2, sign = i % 2 ? -1 : 1;
            float part(int column)
            {
                return projection.at(3, column) + sign * projection.at(row, column);
            }
            const n = Vec3(part(0), part(1), part(2));
            const size = length(n);
            normals[i] = n / size;
            offsets[i] = part(3) / size;
        }
    }

    bool sees(Vec3 centre, float radius) const
    {
        foreach (i; 0 .. 4)
            if (dot(normals[i], centre) + offsets[i] < -radius)
                return false;
        return true;
    }
}

/// So far at most a cut moves what stands there, in yards: 60 yards away and beyond (cut.glsl).
float movesBy(const ref Frame frame) { return frame.cut.open * 6; }

/// Keeps its memory from frame to frame.
struct Plan
{
    private static struct Item
    {
        Batch batch;
        uint instance;
        float distance = 0;         /// only for what is seen through
        ulong[4] key;               /// for sorting: the kind, the model, the part and the picture. All ulong.max for what is seen through
    }

    /// How much of the cards the nearest of one kind of tree needs.
    private static struct Crown
    {
        AssetId model;
        float leaves;
    }

    private Item[] items;
    private Crown[] crowns;
    private uint[] sorted;          /// numbers of items: they are too large to be moved about
    Batch[] batches;
    uint[] order;                   /// numbers of Frame.instances

    void make(const Frame frame, const View view, scope const(Shape)* delegate(AssetId) find)
    {
        items.length = 0;
        items.assumeSafeAppend;
        batches.length = 0;
        batches.assumeSafeAppend;
        order.length = 0;
        order.assumeSafeAppend;
        crowns.length = 0;
        crowns.assumeSafeAppend;
        foreach (number, ref instance; frame.instances)
            if (const shape = find(instance.model))
                add(*shape, instance, cast(uint) number, frame.camera.position, view, movesBy(frame));
        sortItems();
        foreach (number; sorted)
        {
            const item = &items[number];
            const same = batches.length > 0 && isSame(batches[$ - 1], item.batch);
            if (!same)
            {
                batches ~= item.batch;
                batches[$ - 1].first = cast(uint) order.length;
            }
            batches[$ - 1].count++;
            if (item.batch.away < batches[$ - 1].away)
                batches[$ - 1].away = item.batch.away;
            order ~= item.instance;
        }
        foreach (ref batch; batches)
            if (batch.material.blend == Blend.cutout)
                foreach (crown; crowns)
                    if (crown.model == batch.model)
                        batch.leaves = crown.leaves;
        nearestFirst();
    }

    /// Of what is wholly solid the nearest first, so that the paint of what it hides is not worked out.
    private void nearestFirst()
    {
        import std.algorithm : countUntil, sort;

        const end = batches.countUntil!(one => one.shade || one.material.blend != Blend.opaque);
        batches[0 .. end < 0 ? $ : end].sort!((ref a, ref b) => a.away != b.away ? a.away < b.away : a.first < b.first);
    }

    private void add(const ref Shape shape, const ref Instance instance, uint number, Vec3 eye, const View view, float moves)
    {
        const centre = instance.place.transformPoint(shape.centre);
        const m = &instance.place.m;
        const size = length(Vec3((*m)[0], (*m)[1], (*m)[2]));       // the same along all axes
        if (shape.leaves > 0)
            grow(instance.model, leavesAt(length(centre - eye) - shape.radius * size, shape.leaves));
        // a body that moves can leave the box it has at rest
        if (!view.sees(centre, shape.radius * size * (instance.bones.length ? 1.5f : 1) + moves))
            return;
        foreach (i, ref part; shape.parts)
        {
            if (part.shape != 0 && !has(instance.shapes, part.shape))
                continue;
            AssetId picture;
            if (!pictureOf(shape, instance, part.material.texture, picture))
                continue;
            const shade = instance.shade.w > 0;
            if (shade && part.material.blend > Blend.cutout)
                continue;
            Item item;
            item.batch = Batch(instance.model, picture, cast(uint) i, part.material);
            item.batch.shade = shade;
            item.batch.away = length(centre - eye) + shape.radius * size;
            item.instance = number;
            if (part.material.blend > Blend.cutout)
            {
                item.distance = lengthSquared(centre - eye);
                item.key[] = ulong.max;
            }
            else
                item.key = [shade << 8 | part.material.blend, instance.model.value, i, picture.value];
            items ~= item;
        }
    }

    /// Before it is asked what the camera sees: else the far trees would change when one only turns away from a near one.
    private void grow(AssetId model, float leaves)
    {
        foreach (ref crown; crowns)
            if (crown.model == model)
            {
                if (leaves > crown.leaves)
                    crown.leaves = leaves;
                return;
            }
        crowns ~= Crown(model, leaves);
    }

    /// First what is solid, grouped so that equal things follow each other, then what is seen through, the farthest first.
    private void sortItems()
    {
        import std.algorithm : sort;

        sorted.length = items.length;
        foreach (i, ref number; sorted)
            number = cast(uint) i;
        sorted.sort!((one, other) {
            const a = &items[one], b = &items[other];
            static foreach (i; 0 .. 4)
                if (a.key[i] != b.key[i])
                    return a.key[i] < b.key[i];
            if (a.distance != b.distance)
                return a.distance > b.distance;
            return a.instance != b.instance ? a.instance < b.instance : a.batch.part < b.batch.part;
        });
    }
}

/// How much of the cards is drawn so far away: as many fewer as the crown is smaller in the picture, but never less than a third. Ours.
private float leavesAt(float away, float whole) pure nothrow @nogc @safe
{
    const share = away > whole ? whole * whole / (away * away) : 1;
    return share > 1.0f / 3 ? share : 1.0f / 3;
}

unittest // twice as far away a quarter would do, but a third stays. At 1.25 times the distance 1 / 1.5625 is left
{
    assert(leavesAt(10, 20) == 1 && leavesAt(25, 20) == 0.64f && leavesAt(40, 20) == 1.0f / 3);
}

private bool isSame(const Batch a, const Batch b) pure nothrow @nogc @safe
{
    return a.model == b.model && a.part == b.part && a.picture == b.picture && a.shade == b.shade;
}

private bool has(const(ushort)[] shapes, ushort shape) pure nothrow @nogc @safe
{
    foreach (chosen; shapes)
        if (chosen == shape)
            return true;
    return false;
}

/// A part whose texture nobody filled in is not drawn.
private bool pictureOf(const ref Shape shape, const ref Instance instance, uint texture, out AssetId picture) pure nothrow @nogc @safe
{
    const use = shape.textures[texture];
    if (use.slot == TextureSlot.file)
    {
        picture = shape.pictures[texture];
        return use.path != "";
    }
    foreach (fill; instance.fills)
        if (fill.slot == use.slot)
        {
            picture = fill.texture;
            return true;
        }
    return false;
}

version (unittest)
{
    import engine.scene.frame : Camera, Fill;
    import std.algorithm : count;

    private Material blended(Blend blend, ushort texture)
    {
        Material material = {blend: blend, texture: texture};
        return material;
    }
}

unittest // props are drawn together, chosen shapes and filled textures only where asked for, and nothing behind the camera
{
    const tree = Shape([Part(0, 0, 0, 3, blended(Blend.opaque, 0)), Part(0, 0, 3, 3, blended(Blend.alpha, 0))],
        [TextureUse(TextureSlot.file, "bark")], [AssetId(10)], Vec3(0, 0, 1), 1);
    const body_ = Shape([Part(0, 0, 0, 3, blended(Blend.opaque, 0)), Part(5, 0, 3, 3, blended(Blend.opaque, 1)),
        Part(6, 0, 6, 3, blended(Blend.opaque, 1))], [TextureUse(TextureSlot.body_), TextureUse(TextureSlot.hair)],
        [AssetId.init, AssetId.init], Vec3(0, 0, 1), 1);
    const(Shape)* find(AssetId id)
    {
        return id.value == 1 ? &tree : id.value == 2 ? &body_ : null;
    }
    static Instance at(ulong model, float x)
    {
        Instance instance = {model: AssetId(model), place: Mat4.transform(Vec3(x, 0, 0))};
        return instance;
    }
    auto person = at(2, 5);
    person.shapes = [5];
    person.fills = [Fill(TextureSlot.body_, AssetId(20)), Fill(TextureSlot.hair, AssetId(21))];
    const bald = at(2, 6);      // nobody filled in its skin
    Frame frame = {camera: Camera(Vec3(0, 0, 1)), instances: [at(1, 10), person, at(1, 20), at(1, -10), at(3, 5), bald]};

    Plan plan;
    plan.make(frame, View(frame.camera.projection(1)), &find);
    assert(plan.batches.length == 4);
    // the person ends 6 yards away and the nearest trunk 11: what is nearer is drawn first, and hides what lies behind it
    const trunks = plan.batches[2];
    assert(trunks.model.value == 1 && trunks.count == 2 && plan.order[trunks.first .. trunks.first + 2] == [0, 2]);
    assert(plan.batches[0].picture.value == 20 && plan.batches[1].part == 1 && plan.batches[1].picture.value == 21);
    // two trees one behind the other share a draw, but the farther one comes first
    assert(plan.batches[3].material.blend == Blend.alpha && plan.batches[3].count == 2);
    assert(plan.order[plan.batches[3].first .. $] == [2, 0]);

    // What is only a shade is drawn on its own after all that is solid, without the parts that are seen through anyway
    auto thin = at(1, 15);
    thin.shade.w = 0.5f;
    frame.instances ~= thin;
    plan.make(frame, View(frame.camera.projection(1)), &find);
    assert(plan.batches.length == 5 && plan.batches.count!(batch => batch.shade) == 1 && plan.batches[3].shade && plan.batches[3].count == 1 && plan.batches[2].count == 2);
    frame.instances = frame.instances[0 .. $ - 1];

    // The tree ten yards behind the eye is not seen, but a cut that is open two yards can move it by twelve.
    frame.cut.open = 2;
    plan.make(frame, View(frame.camera.projection(1)), &find);
    assert(plan.batches[2].count == 3);
}

unittest // a far tree keeps its leaves when one turns away from a near one. 41 yards away less a radius of 1 is twice the 20 yards: a third
{
    const tree = Shape([Part(0, 0, 0, 3, blended(Blend.cutout, 0))], [TextureUse(TextureSlot.file, "leaves")], [AssetId(10)], Vec3.init, 1, 20);
    const(Shape)* find(AssetId) { return &tree; }
    static Instance at(float x) { Instance one = {model: AssetId(1), place: Mat4.transform(Vec3(x, 0, 0))}; return one; }
    Frame frame = {camera: Camera(Vec3.init), instances: [at(41)]};
    Plan plan;
    plan.make(frame, View(frame.camera.projection(1)), &find);
    assert(plan.batches.length == 1 && plan.batches[0].leaves == 1.0f / 3);
    // one 26 yards behind the eye is not drawn, but counts: 25 yards are 1.25 times the 20
    frame.instances ~= at(-26);
    plan.make(frame, View(frame.camera.projection(1)), &find);
    assert(plan.batches.length == 1 && plan.batches[0].count == 1 && plan.batches[0].leaves == 0.64f);
}
