/// The lanterns that show the way to the gate are seen from wherever one gets a mission or passes, with the camera as it stands at login, 20 yards behind:
/// not covered by the interface, nor by anything that stands in the village, nor by the player.
module engine.apps.studio.test.lanterns;

import engine.apps.studio.scenery : SceneryTables;
import engine.apps.studio.shapes : build, Look;
import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.clicks : unit;
import engine.apps.studio.test.errands : everyBody;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.tooltips : testFonts;
import engine.apps.studio.test.yard : Yard;
import engine.assets.content : Content;
import engine.assets.model : Model;
import engine.client.camera : FollowCamera;
import engine.client.hud : Spot;
import engine.client.view.things : Thing, Things;
import engine.client.view.bulk : clearUntil;
import engine.core.math : cross, dot, length, Mat4, normalized, Quat, Vec3, Vec4;
import engine.game.defs : ClassId;
import engine.game.mapdata : buildCollision, MapTables;
import engine.scene.frame : Camera;
import std.algorithm : max, min;
import std.conv : text;
import std.math : PI;

/// All triangles of what stands there, a box around those of each thing.
private struct Drawn
{
    string thing;
    Vec3[3][] corners;
    Vec3 low = Vec3(float.infinity, float.infinity, float.infinity), high = Vec3(-float.infinity, -float.infinity, -float.infinity);

    void add(Vec3[3] three)
    {
        corners ~= three;
        foreach (p; three)
        {
            low = Vec3(min(low.x, p.x), min(low.y, p.y), min(low.z, p.z));
            high = Vec3(max(high.x, p.x), max(high.y, p.y), max(high.z, p.z));
        }
    }

    /// Whether something of it is between the two.
    bool hides(Vec3 from, Vec3 to) const
    {
        const way = to - from;
        float first = 0, last = 1;
        foreach (i; 0 .. 3)
        {
            static float of(Vec3 p, int i) { return i == 0 ? p.x : i == 1 ? p.y : p.z; }
            const a = (of(low, i) - of(from, i)) / of(way, i), b = (of(high, i) - of(from, i)) / of(way, i);
            first = max(first, min(a, b));
            last = min(last, max(a, b));
        }
        if (first > last)
            return false;
        foreach (ref three; corners)
        {
            const one = three[1] - three[0], two = three[2] - three[0], p = cross(way, two);
            const area = dot(one, p);
            if (area > -1e-9f && area < 1e-9f)
                continue;
            const s = from - three[0], q = cross(s, one);
            const u = dot(s, p) / area, v = dot(way, q) / area, far = dot(two, q) / area;
            if (u >= 0 && v >= 0 && u + v <= 1 && far > 0.001f && far < 0.999f)
                return true;
        }
        return false;
    }
}

private Drawn[] standing(const SceneryTables scene)
{
    Model[string] models;
    Drawn[] all;
    foreach (ref row; scene.things)
    {
        if (row.thing !in models)
        {
            Look[] looks;
            Vec4[] lamps;
            models[row.thing] = build(scene.pieces, row.thing, looks, lamps);
        }
        const model = models[row.thing];
        const turn = Quat.around(Vec3(0, 0, 1), row.turn * PI / 180);
        foreach (x; 0 .. row.columns)
            foreach (y; 0 .. row.rows)
            {
                const place = Mat4.transform(row.position + turn.rotate(Vec3((x - (row.columns - 1) / 2f) * row.across, (y - (row.rows - 1) / 2f) * row.along, 0)),
                    turn, Vec3(row.scale, row.scale, row.scale));
                Drawn one = {thing: row.thing};
                for (size_t i; i < model.indices.length; i += 3)
                {
                    Vec3[3] three;
                    foreach (n, ref corner; three)
                        corner = place.transformPoint(model.vertices[model.indices[i + n]].position);
                    one.add(three);
                }
                all ~= one;
            }
    }
    return all;
}

unittest
{
    const content = Content.named("../..", "free"), looks = content.load!LookTables, village = content.at("tomoshibi");
    const map = buildCollision(village.load!MapTables);
    const there = standing(village.load!SceneryTables);
    auto pair = new Pair(false, ClassId(3), ClassId(4), 10, "free", everyBody, yard: Yard.gated);
    pair.run(60);
    auto window = pair.windows[0];
    const eyes = window.play.presentation.bodyOf(window.play.own).eyes;

    Vec3[] way;
    foreach (ref row; looks.wayPoints)
        way ~= row.position;
    const Things things = {all: [Thing(4, "The way out", null, Vec3(-52, 0, 0), 0, null, false, false, ["way_lantern"], way)]};

    static struct Stands { string where; Vec3 feet; float facing; }
    enum float west = PI;
    string wrong;
    foreach (at; [Stands("start, as one arrives", Vec3(-42, 0, 0), 0), Stands("start", Vec3(-42, 0, 0), west),
            Stands("Akari, to her", Vec3(-33.5f, 0, 0), 0.74f), Stands("Akari", Vec3(-33.5f, 0, 0), west),
            Stands("bridge", Vec3(-12, 0, 1.7f), west), Stands("square", Vec3(4, 0, 0), west), Stands("foot of the stairs", Vec3(19, 0, 0), west), Stands("stairs", Vec3(28, 0, 3), west),
            Stands("Genta, to him", Vec3(42.5f, 0, 6), -0.64f), Stands("Genta", Vec3(42.5f, 0, 6), west)])
        foreach (size; [[1600, 900], [1280, 720]])
        {
            const float aspect = size[0] / float(size[1]);
            window.display.resize(size[0], size[1], testFonts(looks));
            pair.run(1);
            foreach (clock; [0f, 0.5f, 1, 1.5f])              // 5 yards apart at 2.5 a second they are where the next one was after 2 s
            {
                auto follow = FollowCamera(eyes, 2);
                const camera = follow.place(map, at.feet, at.facing, aspect);
                const projection = camera.projection(aspect);
                size_t seen;
                string all;
                foreach (ref lantern; things.draw(clock, camera.position))
                {
                    const middle = lantern.place.transformPoint(Vec3(0, 0, 0)), on = projection * Vec4(middle.x, middle.y, middle.z, 1);
                    if (on.w < 1)
                        continue;
                    const x = (on.x / on.w + 1) / 2 * size[0], y = (1 - on.y / on.w) / 2 * size[1];
                    const over = lantern.place.transformPoint(Vec3(0, 0, 1)), top = projection * Vec4(over.x, over.y, over.z, 1);
                    const tall = 0.7f * (top.y / top.w - on.y / on.w) / 2 * size[1];    // it is 0.77 yards high; in pixels
                    if (x < 0 || x > size[0] || y < 0 || y > size[1] || tall < 0.012f * size[1])
                        continue;
                    string by;
                    // The strip of the mission takes no clicks: 320 by 110 units in the upper right corner
                    bool hidden = window.display.spotAt(x, y).kind != Spot.Kind.none || x > size[0] - 320 * unit * size[1] / 900 && y < 110 * unit * size[1] / 900;
                    // What is so near before the camera is not drawn
                    const line = normalized(middle - camera.position), from = camera.position + line * (clearUntil(20) / dot(line, camera.forward));
                    foreach (height; [0.4f, 1, 1.7f])                       // the player, as three balls
                    {
                        const to = at.feet + Vec3(0, 0, height) - camera.position;
                        hidden |= dot(to, line) < length(middle - camera.position) && length(to - line * dot(to, line)) < 0.6f;
                    }
                    foreach (ref one; there)
                        if (!hidden && one.hides(from, middle))
                        {
                            hidden = true;
                            by = one.thing;
                        }
                    seen += !hidden;
                    all ~= text(" ", cast(int) x, ",", cast(int) y, hidden ? "-" : "+", by);
                }
                if (seen < 3)
                    wrong ~= text("\n", at.where, " ", size, " ", clock, " s: ", seen, " seen;", all, " camera ", camera.position);
            }
        }
    assert(!wrong.length, wrong);
}
