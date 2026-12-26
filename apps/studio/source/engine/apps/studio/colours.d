/// All colours of a thing in one small picture, so that it is drawn in few turns.
module engine.apps.studio.colours;

import engine.apps.studio.shapes : build, Look, PieceDef;
import engine.assets.model : Model, Part, TextureSlot, TextureUse;
import engine.core.math : Vec3, Vec4;
import std.algorithm : max, min;

/// Makes one part of all that has a colour of its own, and one of all that glows, so that a thing with many colours is not drawn in as many turns. Each corner
/// says in the last of its weights which colour it has: 254 the first one, 253 the second. Gives those colours, four bytes each.
ubyte[] gather(ref Model model, ref Look[] looks)
{
    ubyte[] colours;
    uint[] indices;
    indices.reserve(model.indices.length);
    Part[] parts;
    Look[] left;
    TextureUse[] textures;
    void take(Part part, const uint[][] of, Look look)
    {
        part.firstIndex = cast(uint) indices.length;
        foreach (one; of)
            indices ~= one;
        part.indexCount = cast(uint) indices.length - part.firstIndex;
        part.material.texture = cast(ushort) parts.length;
        parts ~= part;
        left ~= look;
        textures ~= TextureUse(TextureSlot.file, "a colour");
    }

    const(uint)[] of(const ref Part part) { return model.indices[part.firstIndex .. part.firstIndex + part.indexCount]; }
    foreach (glows; [false, true])
    {
        const(uint)[][] all;
        size_t last;
        foreach (i, look; looks)
        {
            if (look.ofMood || look.leaves || look.glows != glows)
                continue;
            static ubyte share(float x) { return cast(ubyte)(min(max(x, 0), 1) * 255 + 0.5f); }
            colours ~= [share(look.colour.x), share(look.colour.y), share(look.colour.z), ubyte(255)];
            assert(colours.length / 4 < 128);
            all ~= of(model.parts[i]);
            foreach (index; all[$ - 1])
                model.vertices[index].weights[3] = cast(ubyte)(255 - colours.length / 4);
            last = i;
        }
        if (all.length)
            take(model.parts[last], all, looks[last]);
    }
    foreach (i, look; looks)
        if (look.ofMood || look.leaves)
            take(model.parts[i], [of(model.parts[i])], look);
    model.indices = indices;
    model.parts = parts;
    model.textures = textures;
    looks = left;
    return colours;
}

unittest // two colours and one that glows are two parts and three colours, and each corner says which one is its own
{
    const red = Vec3(1, 0, 0), blue = Vec3(0, 0, 1), one = Vec3(1, 1, 1);
    const PieceDef[3] rows = [{thing: "a", size: one, colour: red}, {thing: "a", size: one, colour: blue}, {thing: "a", size: one, colour: red, glows: true}];
    Look[] looks;
    Vec4[] lamps;
    auto model = build(rows, "a", looks, lamps);
    assert(looks.length == 3 && gather(model, looks) == [255, 0, 0, 255, 0, 0, 255, 255, 255, 0, 0, 255]);
    assert(looks.length == 2 && model.parts.length == 2 && model.parts[0].indexCount == 72 && model.parts[1].firstIndex == 72 && model.parts[1].material.unlit);
    assert(model.vertices[model.indices[0]].weights[3] == 254 && model.vertices[model.indices[71]].weights[3] == 253 && model.vertices[model.indices[72]].weights[3] == 252);
}
