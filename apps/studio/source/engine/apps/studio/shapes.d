/// Builds what stands in a place from simple shapes, as rows say: a thing is a few pieces, and a map names the things and where they stand.
module engine.apps.studio.shapes;

import engine.assets.model : Blend, Material, Model, Part, TextureSlot, TextureUse, Vertex;
import engine.assets.texture : PixelFormat, TextureData;
import engine.core.math : cross, dot, length, Mat4, normalized, Quat, Vec2, Vec3, Vec4;
import engine.apps.studio.colours : gather;
import engine.apps.studio.foliage : clump, dabs, shuffle;
import engine.apps.studio.handmade : handOf, plain, worked, Worn, wornOf;
import engine.apps.studio.roofs : addRibs, addRoof;
import engine.apps.studio.joining : joined;
import engine.apps.studio.sculpting : chamfered, hewn, rod;
import engine.client.view.bulk : Bulk, bulkOf, isGround;
import engine.core.table : Key, MaxLength, Numbered, Table;
import engine.render.renderer : Renderer;
import engine.scene.frame : AssetId, Instance;
import core.memory : GC;
import std.algorithm : canFind, countUntil, filter, max, min;
import std.array : array;
import std.conv : text;
import std.math : abs, cos, PI, sin;

/// Stairs rise along their own x axis, as ramps do. A rod runs along x, and a hoop stands across y: size.y is how thick both are. Blossoms are clumps on a ball.
/// The last four are no shapes: they say where the other pieces of their thing are worn, within a ball of that size around centre, and how much (deep).
enum PieceKind : ubyte { box, column, ball, roof, stairs, rock, rod, hoop, blossom, moss, soot, bare, hollow }

/// Where a piece has its colour from: its own row, or the colours of a mood. There it is the one somebody chose for the whole thing, as it is, darker or
/// lighter, or always the same one of them.
enum Tone : ubyte { own, chosen, darker, lighter, fixed }

/// Of a mood, for everybody to choose from. One more is that of what glows.
enum ubyte moodColours = 12;
/// The columns of the picture with a mood's colours: chosen, darker, lighter, and then each of them and the one that glows.
enum ubyte paletteWidth = 3 + moodColours + 1;

@Table("thing_pieces") struct PieceDef
{
    @Key @Numbered uint id;
    @MaxLength(24) string thing;
    PieceKind kind;
    Vec3 centre;            /// of its floor
    Vec3 size;              /// a roof's floor is the rectangle of its eaves
    float turn = 0;         /// degrees, counter-clockwise
    float top = 1;          /// the width of its top as a share of its floor. Of a roof the length of its ridge
    Vec3 lean;              /// where its top stands, seen from its floor
    float bend = 0;         /// how much higher its two ends along x lie than its middle, and of a roof the corners
    float climb = 0;        /// how much higher its end along x lies than its beginning, while its sides stay upright
    float pitch = 0, roll = 0;      /// degrees that the whole piece is tipped about its own y and x axis, before it is turned
    float edge = 0;         /// how much is taken off the edges of a box, in yards
    float round = 360;      /// degrees of a hoop that are there, half on each side of its top
    float rough = 0;        /// how far the points of a ball wander, as a share of its size, or how much deeper some cuts of a rock go
    ubyte sides = 12;       /// of a column or a ball, or the steps of stairs, or the ribs along a roof, or the cuts of a rock
    ubyte seed;             /// another one is another rock, or another hand
    float crook = 0, chip = 0, brush = 0;  /// what engine.apps.studio.handmade does to it
    float deep = 0;         /// of what is worn: 0 to 1, and of a hollow yards
    Vec3 colour;
    Tone tone;              /// instead of the colour
    ubyte dye;              /// which one of a mood, from 1, when it is a fixed one
    bool glows;             /// shows its colour whatever the light
    float reach = 0;        /// how far it lights as a lamp
    ubyte columns = 1, rows = 1;
    float across = 0, along = 0;
}

@Table("things") struct ThingDef
{
    @Key @Numbered uint id;
    @MaxLength(24) string thing;
    Vec3 position;
    float turn = 0;
    float scale = 1;
    ubyte columns = 1, rows = 1;
    float across = 0, along = 0;
}

package struct Builder
{
    Model model;
    private Vec3[] ways;            /// of the outlines, one for each corner

    void triangle(Vec3 a, Vec3 b, Vec3 c)
    {
        const across = cross(b - a, c - a);
        if (length(across) < 1e-6f)
            return;                 // the point of a cone
        const normal = normalized(across), first = cast(uint) model.vertices.length;
        // three at once: each time that an array grows costs more than what is put into it
        const Vertex[3] corners = [Vertex(a, normal), Vertex(b, normal), Vertex(c, normal)];
        const uint[3] numbers = [first, first + 1, first + 2];
        model.vertices ~= corners[];
        model.indices ~= numbers[];
    }

    void quad(Vec3 a, Vec3 b, Vec3 c, Vec3 d)
    {
        triangle(a, b, c);
        triangle(a, c, d);
    }

    /// Other corners instead of those from here on.
    void become(size_t first, const Vertex[] corners)
    {
        model.indices.length -= model.vertices.length - first;
        model.vertices.length = first;
        // nobody else holds the end of these two. Without this each piece would copy the whole thing
        model.indices.assumeSafeAppend();
        model.vertices.assumeSafeAppend();
        model.vertices ~= corners;
        const before = model.indices.length;
        model.indices.length = before + corners.length;
        foreach (i, ref index; model.indices[before .. $])
            index = cast(uint)(first + i);
    }

    /// Corners from here on at the same place get the same way outwards, so that the outline of a piece has no gaps. Without ink they get none.
    void close(size_t first, bool hasInk = true)
    {
        if (!hasInk)
        {
            foreach (ref vertex; model.vertices[first .. $])
                vertex.weights = [127, 127, 127, 255];
            return;
        }
        const sums = joined(model.vertices[first .. $]);
        foreach (i, ref vertex; model.vertices[first .. $])
        {
            const way = length(sums[i]) > 0.01f ? normalized(sums[i]) : vertex.normal;
            static ubyte part(float share) { return cast(ubyte)(share * 127.5f + 127.5f); }
            vertex.weights = [part(way.x), part(way.y), part(way.z), 255];
        }
    }
}

/// The same number for the same place, -1 to 1.
private float wander(Vec3 at)
{
    const n = sin(at.x * 12.9898f + at.y * 78.233f + at.z * 37.719f) * 43_758.547f;
    return (n - cast(int) n) % 1;
}

/// How a piece is tipped and turned and where it stands, worked out once for all its corners.
package struct Standing
{
    private Vec3 centre;
    private Quat tip;
    private bool tipped;
    private real c, s;

    this(const ref PieceDef piece, Vec3 centre)
    {
        this.centre = centre;
        tipped = piece.pitch || piece.roll;
        if (tipped)
            tip = Quat.around(Vec3(0, 1, 0), -piece.pitch * PI / 180) * Quat.around(Vec3(1, 0, 0), piece.roll * PI / 180);
        c = cos(piece.turn * PI / 180);
        s = sin(piece.turn * PI / 180);
    }

    /// Where a point of the piece is then.
    Vec3 opCall(Vec3 p) const
    {
        if (tipped)
            p = tip.rotate(p);
        return centre + Vec3(p.x * c - p.y * s, p.x * s + p.y * c, p.z);
    }
}

private void add(ref Builder all, const ref PieceDef piece, Vec3 centre, const Worn[] worn, bool outlined)
{
    const first = all.model.vertices.length, half = piece.size * 0.5f, tall = piece.size.z;
    const stands = Standing(piece, centre);
    Vec3 turned(Vec3 p) { return stands(p); }
    // x and y from -1 to 1, z from 0 to 1
    Vec3 at(float x, float y, float z)
    {
        const wide = 1 + (piece.top - 1) * z;
        return turned(Vec3(x * half.x * wide, y * half.y * wide, z * tall + piece.bend * x * x + piece.climb * x / 2) + piece.lean * z);
    }
    /// From yards round the middle of the piece.
    Vec3 inside(Vec3 p) { return at(p.x / half.x, p.y / half.y, p.z / tall + 0.5f); }

    final switch (piece.kind)
    {
    case PieceKind.box:
        if (piece.edge > 0)
        {
            chamfered(piece.size, piece.edge, &all.triangle, &inside);
            break;
        }
        const parts = piece.bend ? 12 : 1;
        foreach (i; 0 .. parts)
        {
            const x = -1 + 2.0f * i / parts, next = -1 + 2.0f * (i + 1) / parts;
            all.quad(at(x, -1, 1), at(next, -1, 1), at(next, 1, 1), at(x, 1, 1));
            all.quad(at(x, 1, 0), at(next, 1, 0), at(next, -1, 0), at(x, -1, 0));
            all.quad(at(x, -1, 0), at(next, -1, 0), at(next, -1, 1), at(x, -1, 1));
            all.quad(at(next, 1, 0), at(x, 1, 0), at(x, 1, 1), at(next, 1, 1));
        }
        all.quad(at(1, -1, 0), at(1, 1, 0), at(1, 1, 1), at(1, -1, 1));
        all.quad(at(-1, 1, 0), at(-1, -1, 0), at(-1, -1, 1), at(-1, 1, 1));
        break;
    case PieceKind.column:
        foreach (i; 0 .. piece.sides)
        {
            const a = 2 * PI * (i + 0.5f) / piece.sides, b = 2 * PI * (i + 1.5f) / piece.sides;
            const x = cos(a), y = sin(a), nextX = cos(b), nextY = sin(b);
            all.quad(at(x, y, 0), at(nextX, nextY, 0), at(nextX, nextY, 1), at(x, y, 1));
            all.triangle(at(0, 0, 1), at(x, y, 1), at(nextX, nextY, 1));
            all.triangle(at(0, 0, 0), at(nextX, nextY, 0), at(x, y, 0));
        }
        break;
    case PieceKind.ball:
        const rings = max(3, piece.sides / 2);
        Vec3 on(int i, int ring)
        {
            const a = 2 * PI * (i % piece.sides) / piece.sides, b = PI * ring / rings;
            const way = Vec3(cos(a) * sin(b), sin(a) * sin(b), -cos(b));
            const far = 1 + piece.rough * wander(way + centre);
            return at(way.x * far, way.y * far, 0.5f + 0.5f * way.z * far);
        }
        foreach (ring; 0 .. rings)
            foreach (i; 0 .. piece.sides)
                all.quad(on(i, ring), on(i + 1, ring), on(i + 1, ring + 1), on(i, ring + 1));
        if (piece.sides > 7)
            smooth(all.model.vertices[first .. $], -1);
        break;
    case PieceKind.rock:
        hewn(piece.size, piece.sides, piece.rough, piece.seed, &all.triangle, &inside);
        break;
    case PieceKind.rod:
        rod(piece.bend ? 14 : 1, piece.sides, false, t => Vec3((2 * t - 1) * half.x, 0, half.z + piece.bend * (2 * t - 1) * (2 * t - 1) + piece.climb * (t - 0.5f)),
            t => piece.size.y * (1 + (piece.top - 1) * t), Vec3(0, 1, 0), &all.triangle, &turned);
        if (piece.sides > 6)
            smooth(all.model.vertices[first .. $], 0.5f);
        break;
    case PieceKind.hoop:
        const whole = piece.round >= 360, arc = piece.round * PI / 180, middle = piece.round > 180 ? tall / 2 : 0;
        rod(max(6, cast(int) piece.round / (piece.size.x < 0.5f ? 36 : 15)), piece.sides, whole, (t) {
            const a = PI / 2 + arc * (0.5f - t);
            return Vec3(cos(a) * half.x, 0, middle + sin(a) * (tall - middle));
        }, t => piece.size.y * (1 + (piece.top - 1) * abs(2 * t - 1)), Vec3(0, 1, 0), &all.triangle, &turned);
        if (piece.sides > 6)
            smooth(all.model.vertices[first .. $], 0.5f);
        break;
    case PieceKind.stairs:
        foreach (i; 0 .. piece.sides)
        {
            const x = -1 + 2.0f * i / piece.sides, low = i / float(piece.sides), high = (i + 1) / float(piece.sides);
            all.quad(at(x, 1, low), at(x, -1, low), at(x, -1, high), at(x, 1, high));
            const next = x + 2.0f / piece.sides;
            all.quad(at(x, -1, high), at(next, -1, high), at(next, 1, high), at(x, 1, high));
            all.quad(at(x, -1, 0), at(next, -1, 0), at(next, -1, high), at(x, -1, high));
            all.quad(at(next, 1, 0), at(x, 1, 0), at(x, 1, high), at(next, 1, high));
        }
        all.quad(at(1, -1, 0), at(1, 1, 0), at(1, 1, 1), at(1, -1, 1));
        break;
    case PieceKind.roof:
        addRoof(all, piece, half, tall, &turned);
        break;
    case PieceKind.blossom:
        foreach (one; clump(piece.size, piece.sides, piece.rough, piece.seed, piece.colour))
        {
            one.position = one.position + centre;
            all.model.indices ~= cast(uint) all.model.vertices.length;
            all.model.vertices ~= one;
        }
        return;
    case PieceKind.moss, PieceKind.soot, PieceKind.bare, PieceKind.hollow:
        return;
    }
    const hand = handOf(piece, centre);
    if (hand.works || worn.length && !piece.glows)
        all.become(first, worked(all.model.vertices[first .. $], hand, worn));
    // what is as thin as paint and has strokes is paint: a trodden place, fallen petals. It lies there and has no outline
    if (outlined)
        all.close(first, !piece.glows && (piece.brush <= 0 || tall > paint));
}

/// Corners at the same place get the same normal, unless it is further from their own than the cosine allows.
private void smooth(Vertex[] vertices, float limit)
{
    const sums = joined(vertices);
    foreach (i, ref vertex; vertices)
    {
        const mean = normalized(sums[i]);
        if (dot(mean, vertex.normal) >= limit)
            vertex.normal = mean;
    }
}

/// So many yards thick at most is what lies on the ground like paint. Ours
private enum float paint = 0.06f;

/// How a part of a thing is painted.
struct Look
{
    Vec3 colour;
    bool glows;
    bool leaves;            /// cards whose corners say what colour they have
    bool ofMood;            /// its corners say which of the mood's colours they have, and the colour here counts for nothing
}

private Look lookOf(const ref PieceDef piece)
{
    return piece.tone == Tone.own ? piece.kind == PieceKind.blossom ? Look(Vec3.init, false, true) : Look(piece.colour, piece.glows) : Look(Vec3.init, piece.glows, false, true);
}

/// Where the colour of a corner is in the picture with a mood's colours, in its first line.
private Vec2 paletteAt(Tone tone, ubyte dye = 0)
{
    const column = tone == Tone.fixed ? 2 + dye : tone - Tone.chosen;
    return Vec2((column + 0.5f) / paletteWidth, 0.5f / moodColours);
}

/// One model for the thing. Pieces that are painted alike are one part, and so are all with colours of a mood.
/// Without outlines it is only for whoever asks what is in the way.
Model build(const PieceDef[] everything, string thing, out Look[] looks, out Vec4[] lamps, bool outlined = true)
{
    const rows = everything.filter!((ref piece) => piece.thing == thing).array;       // they are asked once for each colour
    Builder all;
    foreach (ref piece; rows)
        if (piece.kind < PieceKind.moss)
            foreach (look; [lookOf(piece)] ~ (piece.kind == PieceKind.roof && piece.tone == Tone.own ? [Look(piece.colour * 0.6f)] : null))
                if (!looks.canFind(look))
                    looks ~= look;
    if (!looks.length)
        throw new Exception("there is no thing " ~ thing ~ " in thing_pieces");
    const worn = wornOf(rows, thing);
    foreach (i, look; looks)
    {
        Part part = {firstIndex: cast(uint) all.model.indices.length};
        foreach (ref piece; rows)
        {
            if (piece.kind >= PieceKind.moss)
                continue;
            foreach (x; 0 .. piece.columns)
                foreach (y; 0 .. piece.rows)
                {
                    const centre = piece.centre + Vec3((x - (piece.columns - 1) / 2.0f) * piece.across, (y - (piece.rows - 1) / 2.0f) * piece.along, 0);
                    if (look == lookOf(piece))
                    {
                        const first = all.model.vertices.length;
                        add(all, piece, centre, worn, outlined);
                        if (look.ofMood)
                            foreach (ref vertex; all.model.vertices[first .. $])
                                vertex.uv = paletteAt(piece.tone, piece.dye);
                        if (look.ofMood && piece.kind == PieceKind.roof)
                        {
                            const ribs = all.model.vertices.length;
                            addRibs(all, piece, centre);
                            foreach (ref vertex; all.model.vertices[ribs .. $])
                                vertex.uv = paletteAt(Tone.darker);
                        }
                        if (piece.reach > 0)
                            lamps ~= Vec4(centre.x, centre.y, centre.z + piece.size.z / 2, piece.reach);
                    }
                    if (piece.kind == PieceKind.roof && piece.tone == Tone.own && look == Look(piece.colour * 0.6f))
                        addRibs(all, piece, centre);
                }
        }
        part.indexCount = cast(uint) all.model.indices.length - part.firstIndex;
        part.material.texture = cast(ushort) i;
        part.material.unlit = look.glows;
        if (look.leaves)
        {
            part.material.blend = Blend.cutout;
            part.material.twoSided = true;
            shuffle(all.model.indices[part.firstIndex .. $]);
        }
        all.model.parts ~= part;
        all.model.textures ~= TextureUse(TextureSlot.file, "a colour");
    }
    return all.model;
}

/// The name of the picture with the colours of the mood that shows. Another mood is another picture of the same name.
enum moodPicture = AssetId.of("mood colours");

/// So many yards away all leaves of a crown are drawn, and further away fewer. Ours
private enum float wholeUntil = 22;

/// Gives the renderer the model of a thing, by the name "thing " and its own. Its lamps are where they are on it.
Vec4[] forge(Renderer renderer, const PieceDef[] pieces, string thing, out Bulk bulk)
{
    Look[] looks;
    Vec4[] lamps;
    auto model = build(pieces, thing, looks, lamps);
    if (const rows = plain(pieces, thing))
    {
        Look[] others;
        Vec4[] same;
        bulk = bulkOf(build(rows, thing, others, same, false));
    }
    else
        bulk = bulkOf(model);
    if (!renderer)
        return lamps;
    const colours = gather(model, looks), own = AssetId.of("colours of " ~ thing);
    if (colours.length)
        renderer.add(own, TextureData(PixelFormat.rgba8, cast(uint)(colours.length / 4), 1, [colours]), false, false);
    AssetId[] pictures;
    foreach (look; looks)
    {
        pictures ~= look.ofMood ? moodPicture : look.leaves ? AssetId.of("dabs") : own;
        if (look.leaves && !renderer.holds(pictures[$ - 1]))
            renderer.add(pictures[$ - 1], dabs, false, false);
    }
    renderer.add(AssetId.of("thing " ~ thing), model, pictures, wholeUntil);
    return lamps;
}

/// Everything that the map names, and where its lamps are.
Instance[] raise(Renderer renderer, const PieceDef[] pieces, const ThingDef[] rows, out const(Vec4)[] lamps, ref Bulk[AssetId] bulks)
{
    Instance[] instances;
    Vec4[][string] known;
    GC.disable();           // what is made here stays, and looking for what does not takes longer than making it
    scope (exit)
        GC.enable();
    Vec4[] all;
    foreach (ref row; rows)
    {
        const id = AssetId.of("thing " ~ row.thing);
        if (row.thing !in known)
        {
            Bulk bulk;
            known[row.thing] = forge(renderer, pieces, row.thing, bulk);
            bulks[id] = bulk;
        }
        foreach (one; placed(row, bulks[id]))
        {
            instances ~= one;
            foreach (lamp; known[row.thing])
            {
                const at = one.place.transformPoint(Vec3(lamp.x, lamp.y, lamp.z));
                all ~= Vec4(at.x, at.y, at.z, lamp.w * row.scale);
            }
        }
    }
    lamps = all;
    return instances;
}

/// The things of one row, where they stand.
Instance[] placed(const ref ThingDef row, const ref Bulk bulk)
{
    Instance[] all;
    foreach (x; 0 .. row.columns)
        foreach (y; 0 .. row.rows)
        {
            const position = row.position + Vec3(x * row.across, y * row.along, 0);
            const place = Mat4.transform(position, Quat.around(Vec3(0, 0, 1), row.turn * (PI / 180)), Vec3(1, 1, 1) * row.scale);
            Instance one = {model: AssetId.of("thing " ~ row.thing), place: place, givesWay: !isGround(bulk, place)};
            all ~= one;
        }
    return all;
}

unittest // a box of 2 by 4 by 1 has 12 triangles, and each corner's outline goes away from its middle along all three axes
{
    PieceDef piece = {thing: "box", size: Vec3(2, 4, 1), colour: Vec3(1, 0, 0), reach: 5};
    Look[] looks;
    Vec4[] lamps;
    const model = build([piece], "box", looks, lamps);
    assert(model.indices.length == 36 && model.parts.length == 1 && looks == [Look(Vec3(1, 0, 0))] && lamps == [Vec4(0, 0, 0.5f, 5)]);
    foreach (ref vertex; model.vertices)
    {
        assert(abs(vertex.position.x) == 1 && abs(vertex.position.y) == 2 && (vertex.position.z == 0 || vertex.position.z == 1));
        assert((vertex.weights[0] > 128) == (vertex.position.x > 0) && (vertex.weights[1] > 128) == (vertex.position.y > 0));
        assert((vertex.weights[2] > 128) == (vertex.position.z > 0.5f) && vertex.weights[3] == 255);
        // outwards
        assert(vertex.normal.x * vertex.position.x + vertex.normal.y * vertex.position.y + vertex.normal.z * (vertex.position.z - 0.5f) > 0.4f);
    }
}

unittest // of every kind the surface looks outwards: the triangles together hold a volume above 0
{
    import engine.core.math : dot;
    import std.traits : EnumMembers;

    foreach (kind; EnumMembers!PieceKind)
    {
        if (kind >= PieceKind.moss)
            continue;           // no shape
        if (kind == PieceKind.blossom)
            continue;           // dabs of a brush, each closed, that hold next to nothing
        PieceDef piece = {thing: "one", kind: kind, size: Vec3(4, 2, 2), top: 0.5f};
        if (kind == PieceKind.rod || kind == PieceKind.hoop)
            piece.size.y = 1.5f;
        Look[] looks;
        Vec4[] lamps;
        const model = build([piece], "one", looks, lamps);
        float volume = 0;
        const part = model.parts[0];
        for (size_t i = part.firstIndex; i < part.firstIndex + part.indexCount; i += 3)
            volume += dot(model.vertices[i].position, cross(model.vertices[i + 1].position, model.vertices[i + 2].position)) / 6;
        assert(volume > 3 && volume < 16, text(kind, " ", volume));
    }
}
