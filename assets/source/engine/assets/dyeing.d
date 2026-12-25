/// Other colours for a mesh that brings its own, without a change to its corners.
module engine.assets.dyeing;

import engine.assets.cooked : ColourArea, Mesh;
import engine.assets.texture : TextureData;
import engine.core.math : cross, length, Vec3;
import std.algorithm : max, sum;
import std.typecons : Nullable;

/// The colours of the mesh, with the cloth and its edges in these ones, from 0 to 1 as a picture has them. An area without a colour stays as it is, and so does the
/// material's own. A fold that is darker than the rest of its cloth is as much darker in the new colour, and a light one as much nearer to white. Ours.
TextureData dyed(const ref Mesh mesh, Nullable!Vec3 cloth, Nullable!Vec3 edge) pure @safe
    in (mesh.colours.levels.length)
{
    const from = mesh.colours.levels[0];
    auto to = from.dup;
    foreach (area, wanted; [ColourArea.cloth: cloth, ColourArea.edge: edge])
    {
        if (wanted.isNull)
            continue;
        const most = mainLight(mesh, area);
        foreach (i, one; mesh.areas)
        {
            if (one != area)
                continue;
            const here = light(from, i);
            const share = here > most ? (here - most) / (1 - most) : most > 0 ? here / most : 1;
            foreach (c, value; [wanted.get.x, wanted.get.y, wanted.get.z])
                to[4 * i + c] = cast(ubyte)((here > most ? value + (1 - value) * share : value * share) * 255 + 0.5f);
        }
    }
    auto result = TextureData(mesh.colours.format, mesh.colours.width, mesh.colours.height);
    result.levels = [to];
    return result;
}

/// How light a colour looks, from 0 to 1.
private float light(const(ubyte)[] colours, size_t i) pure nothrow @nogc @safe
{
    return (0.299f * colours[4 * i] + 0.587f * colours[4 * i + 1] + 0.114f * colours[4 * i + 2]) / 255;
}

/// How light an area is where it is not in a fold: the lightest of the colours that cover a quarter of it or more.
private float mainLight(const ref Mesh mesh, ColourArea area) pure @safe
{
    auto covers = new float[mesh.areas.length];
    covers[] = 0;
    for (size_t i; i < mesh.model.indices.length; i += 3)
    {
        const corners = mesh.model.indices[i .. i + 3], a = &mesh.model.vertices[corners[0]];
        const colour = cast(size_t)(a.uv.x * mesh.areas.length);
        if (mesh.areas[colour] == area)
            covers[colour] += length(cross(mesh.model.vertices[corners[1]].position - a.position, mesh.model.vertices[corners[2]].position - a.position));
    }
    float most = 0;
    foreach (i, size; covers)
        if (size >= covers.sum / 4 && size > 0)
            most = max(most, light(mesh.colours.levels[0], i));
    return most;
}

unittest // A cloth of grey 105 with a fold of 42, a light of 180 and a small patch of 200, in the colour 255, 51, 51: the fold has two fifths of it, 102, 20, 20, and the light
// goes half the way from it to white, as 180 is half the way from 105 to 255: 255, 153, 153. The edge and the lantern in it stay, or the edge alone changes
{
    import engine.assets.model : Vertex;
    import engine.assets.texture : PixelFormat;
    import engine.core.math : Vec2;

    Mesh mesh;
    foreach (i, size; [2f, 9, 1, 1, 3, 1])
        foreach (corner; [Vec3(0, 0, 0), Vec3(size, 0, 0), Vec3(0, size, 0)])
        {
            Vertex vertex = {position: corner, uv: Vec2((i + 0.5f) / 6, 0.5f)};
            mesh.model.indices ~= cast(uint) mesh.model.vertices.length;
            mesh.model.vertices ~= vertex;
        }
    static ubyte[] grey(ubyte one) { return [one, one, one, 255]; }
    const lantern = cast(ubyte[]) [255, 192, 74, 128];
    mesh.colours = TextureData(PixelFormat.rgba8, 6, 1, [grey(42) ~ grey(105) ~ grey(180) ~ grey(200) ~ grey(60) ~ lantern]);
    mesh.areas = [ColourArea.cloth, ColourArea.cloth, ColourArea.cloth, ColourArea.own, ColourArea.edge, ColourArea.own];
    const cloth = mesh.dyed(Nullable!Vec3(Vec3(1, 0.2f, 0.2f)), Nullable!Vec3.init).levels[0];
    assert(cloth[0 .. 12] == [102, 20, 20, 255, 255, 51, 51, 255, 255, 153, 153, 255] && cloth[12 .. $] == grey(200) ~ grey(60) ~ lantern);
    const edge = mesh.dyed(Nullable!Vec3.init, Nullable!Vec3(Vec3(0.2f, 0.2f, 1))).levels[0];
    assert(edge[0 .. 16] == mesh.colours.levels[0][0 .. 16] && edge[16 .. 20] == [51, 51, 255, 255] && edge[20 .. $] == lantern);
}
