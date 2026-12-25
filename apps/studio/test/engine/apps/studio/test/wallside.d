/// With one's back to a wall, a ledge or a bank, on every map: the camera comes to rest, one's own body is seen, and what one sees can be clicked.
module engine.apps.studio.test.wallside;

import engine.apps.studio.test.hiding : frameOf, seen;
import engine.apps.studio.test.outlook : aspect, eyes, Stage, stageOf;
import engine.assets.content : Content;
import engine.client.camera : FollowCamera;
import engine.client.view.bulk : freeBefore, isGround;
import engine.client.view.thinning : Others, Standing, Thinning;
import engine.core.math : dot, length, Vec3;
import engine.game.collision : Capsule;
import std.algorithm : max, min;
import std.conv : text;
import std.math : abs, cos, PI, round, sin;

private enum string[] maps = ["court", "tomoshibi", "old_road", "empty_shrine", "old_crossing", "inner_world"];

/// Somebody stands there, and turns the back to what is behind them.
private struct Place
{
    Vec3 feet;
    float facing = 0;
}

/// Every place that one can walk to from a marker, in steps of so many yards, up and down with the ground.
private Vec3[] floorOf(const ref Stage stage, float step)
{
    Vec3[] all, open;
    bool[int[3]] known;
    bool stand(Vec3 near, out Vec3 feet)
    {
        enum float radius = 0.39f;
        const from = near + Vec3(0, 0, 1.2f);
        const ground = stage.collision.below(from, radius, 2.5f);
        feet = from - Vec3(0, 0, ground.drop + radius - 0.02f);
        return ground.found && ground.normal.z > 0.64f && !stage.collision.isIn(Capsule(feet, radius, 2), 0.05f);
    }
    void visit(Vec3 near)
    {
        Vec3 feet;
        if (!stand(near, feet))
            return;
        const int[3] cell = [cast(int) round(feet.x / step), cast(int) round(feet.y / step), cast(int) round(feet.z / 2)];
        if (cell in known)
            return;
        known[cell] = true;
        open ~= feet;
    }
    foreach (at; stage.places)
        visit(at);
    while (open.length)
    {
        const here = open[$ - 1];
        open = open[0 .. $ - 1];
        all ~= here;
        foreach (way; [Vec3(step, 0, 0), Vec3(-step, 0, 0), Vec3(0, step, 0), Vec3(0, -step, 0)])
            if (stage.collision.isClear(here + Vec3(0, 0, 1.2f), here + way + Vec3(0, 0, 1.2f), true))
                visit(here + way);
    }
    return all;
}

/// Those with something solid closer than 1.5 yards, with the back to it.
private Place[] wallsOf(const ref Stage stage, float step)
{
    Place[] all;
    foreach (feet; floorOf(stage, step))
        foreach (turn; 0 .. 8)
        {
            const facing = turn * PI / 4, chest = feet + Vec3(0, 0, 1);
            if (!stage.collision.isClear(chest, chest - Vec3(cos(facing), sin(facing), 0) * 1.5f, true))
                all ~= Place(feet, facing);
        }
    return all;
}

private FollowCamera cameraAt(float yards, float pitch)
{
    auto camera = FollowCamera(eyes, 2);
    camera.zoom(yards - 20);
    camera.pass(10);
    camera.turn(0, (pitch + 10) * (PI / 180));
    return camera;
}

/// Those places, but no more than so many for each map, evenly spread, and every marker.
private Place[] chosen(const ref Stage stage, size_t most)
{
    const all = wallsOf(stage, 1.5f);
    Place[] some;
    for (size_t i = 0; i < all.length; i += max(1, all.length / most))
        some ~= all[i];
    foreach (i, at; stage.places)
        some ~= Place(at, stage.facings[i]);
    return some;
}

unittest // With the mouse held still the camera stands still for 5 seconds, wherever it came from. It is 5 yards away or as far as one chose, and looking up as far as on
// level ground: 1.9 yards over its sine, less a ninth. The head and the middle of the body are seen. Once the wheel had it in and out for ever, looking up at a wall
{
    const content = Content.named("../..", "free");
    foreach (name; maps)
    {
        const stage = stageOf(content, name);
        auto places = chosen(stage, 12);
        if (name == "tomoshibi")
            places ~= [Place(Vec3(-33.8f, 12.4f, 0), 0), Place(Vec3(33.6f, 17, 0), PI), Place(Vec3(-8.3f, 13.6f, -2), 3 * PI / 2), Place(Vec3(-54.5f, 20, 0), 0)];
        if (name == "old_crossing")
            places ~= Place(Vec3(43.6f, 6, 0), PI);
        if (name == "empty_shrine")
            places ~= [Place(Vec3(-25, 2.7f, 0), 0), Place(Vec3(-25, 2.7f, 0), PI)];
        if (name == "old_road")
            places ~= [Place(Vec3(35.8f, 13.2f, 0), 3 * PI / 2), Place(Vec3(35.8f, 13.2f, 0), PI / 2)];
        foreach (ref one; places)
            foreach (yards; [5, 9, 20, 32, 50])
                foreach (pitch; [-89f, -60, -30, -10, 0, 10, 30, 45, 60, 89])
                {
                    Vec3 at(ref FollowCamera camera) { return camera.place(stage.collision, one.feet, one.facing, aspect).position; }
                    auto still = cameraAt(yards, pitch), glides = cameraAt(5, pitch);
                    const rest = at(still);
                    const where = text(name, " ", one, " from ", yards, " at ", pitch, ": ");
                    glides.zoom(yards - 5);
                    foreach (i; 0 .. 60)
                    {
                        glides.pass(0.2f);              // out in 1.5 s, and back from a wall in 45 / 7 s
                        const now = at(glides);
                        assert(i < 35 || length(now - rest) < 0.001f, text(where, now, " and not ", rest));
                        still.pass(0.0833f);
                        assert(length(at(still) - rest) < 0.001f, text(where, "it moves"));
                    }
                    // Under an eave it looks from 1.5 yards instead of 1.9
                    const away = length(rest - one.feet - Vec3(0, 0, eyes)), up = sin(pitch * PI / 180);
                    assert(away > min(5f, yards, up > 0 ? 1.5f / up - 1 / 9f : 99) - 0.41f, text(where, away));
                    if (abs(pitch) > 30 || yards == 32)
                        continue;
                    const own = seen(stage, one.feet, one.facing, yards, pitch, Standing(one.feet, eyes), false);
                    assert(own.core || own.now >= 6, text(where, "one does not see oneself: ", own));     // a rail may cross the middle
                }
    }
}

unittest // Along a wall at 7 yards a second the camera moves no further from one picture to the next than one runs, 0.1167 yards, where nothing begins or ends beside it
{
    const stage = stageOf(Content.named("../..", "free"), "tomoshibi");
    foreach (pitch; [-30f, -10, 10, 30, 60])
    {
        auto camera = cameraAt(20, pitch);
        Vec3 was;
        foreach (i; 0 .. 60)                            // along the outer wall in the west
        {
            camera.pass(1 / 60f);
            const now = camera.place(stage.collision, Vec3(-54.5f, 20 + i * 7 / 60f, 0), 0, aspect).position;
            assert(!i || length(now - was) < 0.118f, text(pitch, " ", i, " ", length(now - was)));
            was = now;
        }
    }
}

unittest // What one sees can be clicked, with the back to a wall or a ledge, and through a gate that is only dots. Nobody whom a pillar or a house hides can be
{
    import engine.client.targeting : Candidate, PickFrame;
    import engine.game.defs : Tables;
    import engine.game.rules : Rules;
    import engine.game.unit : UnitId;
    import engine.game.world : World;

    static struct Click { string map; Vec3 own; float facing; Vec3 other; bool hits; }
    const content = Content.named("../..", "free");
    const rules = new Rules(content.load!Tables);
    foreach (ref one; [Click("tomoshibi", Vec3(-54.5f, 20, 0), 0, Vec3(-44.5f, 20, 0), true),
            Click("old_crossing", Vec3(43.6f, 6, 0), PI, Vec3(33.6f, 6, 0), true),
            Click("tomoshibi", Vec3(33.6f, 17, 0), PI, Vec3(27, 17, 0), true),
            Click("tomoshibi", Vec3(-32.6f, 4.55f, 0), 0, Vec3(-27, 4.55f, 0), true),      // a post of the red gate stands at the back
            Click("tomoshibi", Vec3(-42, 4.55f, 0), 0, Vec3(-32.7f, 4.55f, 0), false),      // and here before the other
            Click("tomoshibi", Vec3(-33.8f, 12.4f, 0), 0, Vec3(-19.9f, 12.3f, 0), false),
            Click("court", Vec3(-14, 6, 0), 0, Vec3(-3.9f, 6, 0), false),
            Click("old_crossing", Vec3(-17, 9, 0), 0, Vec3(-7.15f, 9, 0), false)])
    {
        const stage = stageOf(content, one.map);
        const world = new World(rules, stage.collision, rules.tables.matchModes[0].id, 1);
        foreach (yards; [5, 9, 20, 32, 50])
        {
            Thinning thinning;
            const frame = frameOf(stage, one.own, one.facing, yards, -10, Standing(one.other, eyes), false, &thinning);
            const view = PickFrame(frame.camera, [1600, 900], aspect, [Candidate(UnitId(2), one.other, true, true)], &thinning.shows);
            const to = one.other + Vec3(0, 0, 1.4f) - frame.camera.position, edge = frame.camera.towards(1, 1, aspect);
            const deep = dot(to, frame.camera.forward), wide = dot(edge, frame.camera.forward);
            const who = view.at(dot(to, frame.camera.right) / deep / (dot(edge, frame.camera.right) / wide), dot(to, frame.camera.up) / deep / (dot(edge, frame.camera.up) / wide), world);
            assert((who == UnitId(2)) == one.hits, text(one, " from ", yards, ": ", who));
        }
    }
}

unittest // No hill is drawn over a place where one can stand: with the back to it the whole picture was black. One stands in it if the way up from the head and the way down both meet it
{
    const content = Content.named("../..", "free");
    foreach (name; maps)
    {
        const stage = stageOf(content, name);
        foreach (feet; floorOf(stage, 1.5f))
        {
            const head = feet + Vec3(0, 0, eyes);
            foreach (ref one; stage.instances)
                if (isGround(stage.bulks[one.model], one.place))
                    assert(freeBefore(head, head + Vec3(0, 0, 60), stage.bulks[one.model], one.place) > 1
                        || freeBefore(head, head - Vec3(0, 0, 60), stage.bulks[one.model], one.place) > 1, text(name, " ", feet));
        }
    }
}
