/// The forged pieces and their signs as they lie in data: what can be dyed, whose joints they have, and that no item has their looks as its own.
module engine.apps.studio.test.forged;

import engine.apps.studio.scenery : SceneryTables;
import engine.apps.studio.tables : LookTables;
import engine.assets.content : Content;
import engine.assets.cooked : ColourArea, Mesh, Meshes;
import engine.assets.dyeing : dyed;
import engine.client.view.bodycut : BodyPart;
import engine.core.math : cross, length, Vec3;
import engine.game.itemdefs : ItemPlace;
import std.algorithm : any, count, startsWith;
import std.conv : text;
import std.typecons : Nullable;

/// How much of a mesh each area covers, of 1.
private float[ColourArea.max + 1] sharesOf(const ref Mesh mesh)
{
    float[ColourArea.max + 1] shares = 0;
    float all = 0;
    for (size_t i; i < mesh.model.indices.length; i += 3)
    {
        const a = &mesh.model.vertices[mesh.model.indices[i]];
        const b = mesh.model.vertices[mesh.model.indices[i + 1]].position, c = mesh.model.vertices[mesh.model.indices[i + 2]].position;
        const size = length(cross(b - a.position, c - a.position));
        shares[mesh.areas[cast(size_t)(a.uv.x * mesh.areas.length)]] += size;
        all += size;
    }
    foreach (ref share; shares)
        share /= all;
    return shares;
}

unittest // Nine pieces, three for each place. On each the cloth covers at least a quarter, the edge at least a fiftieth, and something stays the material's own. Two dyes change just these
{
    const content = Content.named("../..", "free");
    const looks = content.load!LookTables;
    auto meshes = new Meshes(content.files);
    const joints = meshes.read(content.load!SceneryTables.bodies[0].mesh).bones.length;
    size_t[ItemPlace.max + 1] at;
    foreach (ref row; looks.clothes)
    {
        if (!row.mesh.startsWith("forged_"))
            continue;
        at[row.place]++;
        const mesh = meshes.read(row.mesh);
        const shares = mesh.sharesOf;
        assert(mesh.bones.length == joints && mesh.areas.length == mesh.colours.width, row.mesh);
        assert(shares[ColourArea.cloth] >= 0.25f && shares[ColourArea.edge] >= 0.02f && shares[ColourArea.own] > 0, text(row.mesh, shares));
        const other = mesh.dyed(Nullable!Vec3(Vec3(0, 1, 0)), Nullable!Vec3(Vec3(0, 0, 1)));
        foreach (i, area; mesh.areas)
            assert((other.levels[0][4 * i .. 4 * i + 4] == mesh.colours.levels[0][4 * i .. 4 * i + 4]) == (area == ColourArea.own), row.mesh);
        assert(row.hides.has(BodyPart.mouth) == (row.place == ItemPlace.face) && row.hides.has(BodyPart.body) == (row.place == ItemPlace.body));
        assert(!looks.items.any!(item => item.look == row.look), "somebody can have this already");
    }
    assert(at[ItemPlace.body] == 3 && at[ItemPlace.back] == 3 && at[ItemPlace.face] == 3);
}

unittest // Each of the eight signs lies ready for each of the three places, wholly in the colour of the edges. The colours are numbered from 1 without a gap, as the lines of a picture are
{
    const content = Content.named("../..", "free");
    const looks = content.load!LookTables;
    auto meshes = new Meshes(content.files);
    foreach (ref sign; looks.forgeSigns)
        foreach (place; [ItemPlace.body, ItemPlace.back, ItemPlace.face])
            assert(looks.clothesSigns.count!((ref const row) => row.sign == sign.id && row.place == place) == 1);
    assert(looks.clothesSigns.length == 24);
    foreach (ref row; looks.clothesSigns)
    {
        const mesh = meshes.read(row.mesh);
        assert(mesh.areas == [ColourArea.edge] && mesh.model.indices.length <= 3 * 500, row.mesh);
    }
    foreach (i, ref row; looks.forgeColours)
        assert(row.id.value == i + 1);
}
