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

/// All that a mesh can look like in these colours, line by line, so that one picture is enough and things in different colours are drawn together: see lineOf. The last
/// line is the piece before it has any colour, nearly black with its folds. Ours.
TextureData dyedLines(const ref Mesh mesh, const Vec3[] colours) pure @safe
    in (mesh.colours.levels.length && mesh.colours.height == 1)
{
    alias Wanted = Nullable!Vec3;
    const own = mesh.colours.levels[0];
    const(ubyte)[][] cloths = [own], edges = [own];
    foreach (colour; colours)
    {
        cloths ~= mesh.dyed(Wanted(colour), Wanted.init).levels[0];
        edges ~= mesh.dyed(Wanted.init, Wanted(colour)).levels[0];
    }
    ubyte[] all;
    foreach (cloth; cloths)
        foreach (edge; edges)
            foreach (i; 0 .. own.length / 4)
                all ~= (i < mesh.areas.length && mesh.areas[i] == ColourArea.edge ? edge : cloth)[4 * i .. 4 * i + 4];
    foreach (i; 0 .. own.length / 4)
    {
        const dark = cast(ubyte)(light(own, i) * 40);
        all ~= [dark, dark, dark, own[4 * i + 3]];
    }
    auto result = TextureData(mesh.colours.format, mesh.colours.width, cast(typeof(mesh.colours.height))(cloths.length * edges.length + 1));
    result.levels = [all];
    return result;
}

/// For Instance.dye: where the line with these two lies, of so many colours. 0 is the one that the mesh brings. The corners of a mesh are in the middle of its only line.
float lineOf(uint colours, uint cloth, uint edge) pure nothrow @nogc @safe
    in (cloth <= colours && edge <= colours)
{
    return (cloth * (colours + 1) + edge + 0.5f) / ((colours + 1) * (colours + 1) + 1) - 0.5f;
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

unittest // One cloth of grey 100, one edge of 200 and a lantern, in one colour more, red: four lines of three, the second with a red edge, the third with a red cloth. The fifth
// is dark: 40 hundredths of their light, 15, 31 and, for a yellow of 255, 204, 0 with a light of 0.769, 30. With 1 colour the third line is at 2.5 of 5
{
    import engine.assets.model : Vertex;
    import engine.assets.texture : PixelFormat;
    import engine.core.math : Vec2;

    Mesh mesh;
    foreach (i; 0 .. 3)
        foreach (corner; [Vec3(0, 0, 0), Vec3(1, 0, 0), Vec3(0, 1, 0)])
        {
            Vertex vertex = {position: corner, uv: Vec2((i + 0.5f) / 3, 0.5f)};
            mesh.model.indices ~= cast(uint) mesh.model.vertices.length;
            mesh.model.vertices ~= vertex;
        }
    mesh.areas = [ColourArea.cloth, ColourArea.edge, ColourArea.own];
    mesh.colours = TextureData(PixelFormat.rgba8, 3, 1, [[100, 100, 100, 255, 200, 200, 200, 255, 255, 204, 0, 255]]);
    const all = mesh.dyedLines([Vec3(1, 0, 0)]);
    ubyte[] at(size_t line, size_t column) { return all.levels[0][(line * 3 + column) * 4 .. (line * 3 + column) * 4 + 3].dup; }
    assert(all.width == 3 && all.height == 5 && all.levels[0].length == 60);
    assert(at(0, 0) == [100, 100, 100] && at(0, 1) == [200, 200, 200] && at(1, 0) == [100, 100, 100] && at(1, 1) == [255, 0, 0]);
    assert(at(2, 0) == [255, 0, 0] && at(2, 1) == [200, 200, 200] && at(3, 0) == [255, 0, 0] && at(3, 1) == [255, 0, 0] && at(3, 2) == [255, 204, 0]);
    assert(at(4, 0) == [15, 15, 15] && at(4, 1) == [31, 31, 31] && at(4, 2) == [30, 30, 30]);
    assert(lineOf(1, 1, 0) == 0 && lineOf(1, 0, 0) == 0.1f - 0.5f);
}
