/// The importers against a real client. Skipped, with a line saying so, where there is none.
module engine.apps.cook.map;

version (unittest)
{
    import engine.assets.files : FileSource;
    import engine.core.math : cross, dot, Vec3;
    import std.algorithm : canFind, count, endsWith, filter, map, sum;
    import std.stdio : writeln;

    import engine.formats.client : clientFiles;
    import engine.formats.map : readMap, readModel, WholeMap;
    import engine.platform.files : localSetting, OpenFile;

    private FileSource client()
    {
        const folder = localSetting("../..", "wow");
        if (folder == "")
        {
            writeln("SKIPPED: the tests with WoW's files need the client's folder in local/wow.txt");
            return null;
        }
        return clientFiles(name => &new OpenFile(folder ~ "/" ~ name).readAt);
    }

    /// The highest point of the solid triangles straight below.
    private float floorBelow(const WholeMap whole, Vec3 from)
    {
        float best = -float.infinity;
        foreach (placement; whole.placements)
        {
            const solid = whole.models[placement.path].solid;
            for (size_t i = 0; i < solid.length; i += 3)
            {
                const a = placement.place.transformPoint(solid[i]), b = placement.place.transformPoint(solid[i + 1]),
                    c = placement.place.transformPoint(solid[i + 2]);
                const n = cross(b - a, c - a);
                if (n.z == 0)
                    continue;
                const z = a.z - ((from.x - a.x) * n.x + (from.y - a.y) * n.y) / n.z;
                const p = Vec3(from.x, from.y, z);
                const s = n.z > 0 ? 1 : -1;
                if (z <= from.z && z > best && cross(b - a, p - a).z * s >= 0 && cross(c - b, p - b).z * s >= 0
                    && cross(a - c, p - c).z * s >= 0)
                    best = z;
            }
        }
        return best;
    }
}

unittest // Nagrand Arena, against the counts of audit 9, which another program took from the same files
{
    import std.math : abs;

    auto files = client;
    if (!files)
        return;
    const whole = readMap(files, "pvpzone05");
    assert(whole.tiles.length == 9 && whole.tiles.map!(tile => tile.chunks.length).sum == 2304);

    size_t ground, bare;
    foreach (tile; whole.tiles)
        foreach (chunk; tile.chunks)
        {
            bare += chunk.layers.length == 0;
            foreach (row; 0 .. 8)
                foreach (column; 0 .. 8)
                    ground += chunk.isHole(row, column) ? 0 : 4;
        }
    assert(ground == 585_696 && bare == 1679);

    size_t props, triangles, batches, solid;
    foreach (placement; whole.placements)
    {
        const model = whole.models[placement.path];
        if (placement.path.endsWith(".wmo"))
        {
            assert(model.indices.length / 3 == 8217 && model.parts.length == 12 && model.solid.length / 3 == 4117);
            continue;
        }
        props++;
        triangles += model.indices.length / 3;
        batches += model.parts.length;
        solid += model.solid.length / 3;
    }
    assert(whole.placements.length == 36 && props == 35 && whole.models.length == 13);
    assert(triangles == 3774 && batches == 44 && solid == 170);
    assert(whole.textures.length == 32);
    assert(abs(floorBelow(whole, Vec3(4055.5, 2935.0, 30)) - 13.57) < 0.01);
}

unittest // the human male, and what is left of him without hair styles, robes and gloves
{
    auto files = client;
    if (!files)
        return;
    const human = readModel(files, "character/human/male/humanmale.m2");
    assert(human.vertices.length == 5264 && human.indices.length / 3 == 6356 && human.parts.length == 61);
    assert(human.attachments.length == 39 && human.solid.length / 3 == 12);
    auto bare = human.parts.filter!(part => [0, 3, 101, 201, 301, 401, 501, 702, 1301, 1501].canFind(part.shape));
    assert(bare.save.count == 11 && bare.map!(part => part.indexCount).sum / 3 == 1110);

    size_t agree, all;
    for (size_t i = 0; i < human.indices.length; i += 3)
    {
        const a = human.vertices[human.indices[i]], b = human.vertices[human.indices[i + 1]], c = human.vertices[human.indices[i + 2]];
        agree += dot(cross(b.position - a.position, c.position - a.position), a.normal) > 0;
        all++;
    }
    assert(agree > all * 98 / 100);

    import engine.formats.armour : Outfit;
    import engine.formats.body_ : Looks, readBody;

    const Looks looks = {race: 1, sex: 0, skin: 0, face: 1, hairStyle: 3, hairColour: 3, beard: 0};
    const body_ = readBody(files, looks, Outfit.init);
    assert(body_.skin.width == 512 && body_.skin.levels.length == 10 && body_.hair.levels.length > 0);
    foreach (group; [1, 100, 200, 300, 400, 500, 700, 1300, 1500])
        assert(body_.shapes.count!(shape => shape >= group && shape < group + 99) == 1);
}

unittest // feet stay where they are put: how fast the planted foot goes back must be the ground speed of the motion
{
    import engine.client.view.bodypose : BodyPose, sample, toMatrices;
    import engine.client.view.motions : Motion, MotionSet, MotionTables;
    import engine.core.math : Mat4;
    import engine.core.tabletext : loadTables;
    import engine.formats.motion : clipPathOf, readBones, readClips;
    import engine.platform.files : readTextFile;
    import std.algorithm : sort;
    import std.array : array;
    import std.math : abs;

    auto files = client;
    if (!files)
        return;
    enum path = "character/human/male/humanmale.m2";
    const file = files.read(path);
    const bones = readBones(file);
    const defs = loadTables!MotionTables(["motions": readTextFile("../../data/look/motions.txt")]).motions;
    const set = MotionSet(defs, readClips(file, defs.map!(def => uint(def.clip)).array,
        (number, variation) => files.read(clipPathOf(path, number, variation))));
    assert(bones.length == 138);

    // the soles: the middle of the lowest points of each bone that has some
    Vec3[ubyte] sums;
    uint[ubyte] counts;
    foreach (ref vertex; readModel(files, path).vertices)
        if (vertex.position.z < 0.08f)
        {
            sums.require(vertex.bones[0]) += vertex.position;
            counts.require(vertex.bones[0])++;
        }
    foreach (motion; [Motion.walk, Motion.run, Motion.back, Motion.runFast, Motion.landRunning])
    {
        const clip = &set.entries[motion].variations[0];
        enum moments = 60;
        float[] speeds;
        foreach (bone, sum; sums)
        {
            if (counts[bone] <= 5)
                continue;
            Vec3[moments] way;
            float lowest = float.infinity;
            foreach (i, ref place; way)
            {
                BodyPose pose;
                Mat4[] matrices;
                sample(*clip, clip.length * float(i) / moments, pose);
                toMatrices(bones, pose, 0, 0, matrices);
                place = matrices[bone].transformPoint(sum / counts[bone]);
                lowest = place.z < lowest ? place.z : lowest;
            }
            foreach (i; 1 .. moments)
                if (way[i].z < lowest + 0.03f && way[i - 1].z < lowest + 0.03f)
                    speeds ~= abs(way[i].x - way[i - 1].x) * moments * 1000 / clip.length;
        }
        speeds.sort;
        const middle = speeds[$ / 2], pace = set.entries[motion].groundSpeed;
        writeln(motion, ": the foot goes ", middle, " yards a second, the table says ", pace);
        assert(abs(middle - pace) < 0.05 * pace);
    }
}
