/// The cut that a blade of light burns into the ground or a wall, and how it cools down. Every number here is ours.
module engine.client.view.scars;

import engine.client.view.attachments : Points;
import engine.client.view.bladelight : add, runOf, swing, through;
import engine.client.view.drawn : band;
import engine.client.view.matter : chance, smooth;
import engine.client.view.swing : Held;
import engine.client.view.visuals : Visual;
import engine.core.math : cross, dot, length, lerp, normalized, Vec3;
import engine.game.collision : CollisionMap;
import engine.scene.effects : Triangles;
import engine.scene.frame : Camera;
import std.algorithm : clamp, max, min;
import std.math : abs, sqrt;

private enum up = Vec3(0, 0, 1);

/// Where the blade, and its light so much further on, runs through the ground or a wall. A row can say how long the cut is at most.
void burn(ref Visual v, const ref Points body_, const CollisionMap map)
{
    if (map && (!v.row.riseMs || v.age <= v.row.riseMs))
        v.swing(body_, (ref const Held at) { v.cutAt(body_.chest, at, map); });
}

private void cutAt(ref Visual v, const Vec3 from, const ref Held blade, const CollisionMap map)
{
    const tip = blade.tip, way = normalized(tip - from, blade.way);
    const end = from + way * (length(tip - from) + v.row.travel);
    float share = map.freeShare(from, end, true);
    Vec3 at = lerp(from, end, share), out_ = -way;
    if (share >= 1)                         // nothing before it: down to the floor
    {
        const low = Vec3(end.x, end.y, end.z - 6);
        share = map.freeShare(end, low, true);
        if (share >= 1)
            return;
        at = lerp(end, low, share);
        out_ = up;
    }
    // The surface, from two more places close beside this one. The blade can meet it so flat that they find it only far along, but no further back than the chest
    const back = min(1f, 0.9f * length(at - from));
    const x = normalized(cross(out_, abs(out_.z) > 0.7f ? Vec3(1, 0, 0) : up)), y = cross(out_, x);
    Vec3[2] beside = [at + x * 0.02f, at + y * 0.02f];
    foreach (ref one; beside)
        one = lerp(one + out_ * back, one - out_ * back, map.freeShare(one + out_ * back, one - out_ * back, true));
    auto face = normalized(cross(beside[0] - at, beside[1] - at), out_);
    if (dot(face, out_) < 0)
        face = face * -1;
    at += face * 0.05f;
    if (v.path.length && length(at - v.path[$ - 1]) < 0.12f)
        return;
    // Of a longer sweep the end is what stays
    while (v.row.trailLength && v.path.length && runOf(v) + length(at - v.path[$ - 1]) > v.row.trailLength)
    {
        v.path = v.path[1 .. $];
        v.hands = v.hands[1 .. $];
        v.ages = v.ages[1 .. $];
    }
    v.add(at, face, blade.age);
}

/// The cut that was burnt. White at first, then in its own colour, then dark, and thinner all the while.
void scar(ref Triangles to, const ref Camera camera, const ref Visual v)
{
    const row = v.row;
    const n = v.path.length;
    if (n < 2)
        return;
    const share = clamp(v.age / row.durationMs, 0f, 1f), hot = 1 - smooth((share - 0.12f) / 0.33f), warm = 1 - smooth((share - 0.45f) / 0.3f);
    const Vec3 burnt = Vec3(0.05f, 0.03f, 0.07f), own = row.edgeColour * (v.light / 255);
    const rim = lerp(burnt, own, warm), core = lerp(lerp(burnt, own, warm), row.colour * (v.light / 255), hot);
    const wide = row.width * (share < 0.8f ? 1 : 1 - (share - 0.8f) / 0.2f);
    // A long way between two places, or another slope, is another wall or another floor. Each piece runs out into a point by itself
    for (size_t from, past; from < n; from = past)
    {
        past = from + 1;
        while (past < n && length(v.path[past] - v.path[past - 1]) < 2.5f && dot(v.hands[past], v.hands[past - 1]) > 0.9f)
            past++;
        if (past - from > 1)
            piece(to, v.path[from .. past], v.hands[from .. past], wide, v.owner.value * 13, rim, core);
    }
}

private void piece(ref Triangles to, const(Vec3)[] path, const(Vec3)[] faces, float wide, uint seed, const Vec3 rim, const Vec3 core)
{
    enum steps = 2;                         // the places lie close already
    const n = path.length, many = (n - 1) * steps;
    float whole = 0, run = 0;
    foreach (i; 1 .. n)
        whole += length(path[i] - path[i - 1]);
    Vec3[4][2] lines;                       // of this place and of the one before: edge, core, core, edge. Beside each other, for what is farther away is drawn first
    foreach (k; 0 .. many + 1)
    {
        const i = min(k / steps, n - 2);
        // By its length and not by its places: they lie closer where the blade was slow
        const float part = float(k - i * steps) / steps, long_ = length(path[i + 1] - path[i]), t = min(1f, (run + long_ * part) / max(whole, 0.01f));
        if (k % steps == steps - 1)
            run += long_;
        const at = through(path, i, part);
        const last = part >= 0.5f ? min(i + 2, n - 1) : i + 1, first = part < 0.5f && i ? i - 1 : i;
        const along = normalized(path[last] - path[first], Vec3(1, 0, 0));
        const across = normalized(cross(along, faces[i]), Vec3(0, 1, 0));
        const taper = sqrt(max(0f, 4 * t * (1 - t))) * (0.75f + 0.5f * chance(cast(uint) k + seed, 83));
        const Vec3 side = across * (wide * taper / 2);
        const b = k % 2, a = 1 - b;
        lines[b][0] = at - side;
        lines[b][1] = at - side * 0.5f;
        lines[b][2] = at + side * 0.5f;
        lines[b][3] = at + side;
        if (!k)
            continue;
        band(to, lines[a][0], lines[a][1], lines[b][0], lines[b][1], rim);
        band(to, lines[a][1], lines[a][2], lines[b][1], lines[b][2], core);
        band(to, lines[a][2], lines[a][3], lines[b][2], lines[b][3], rim);
    }
}

unittest // Three places on the floor and three on a wall are two pieces of 2 * 2 steps, 18 corners each: 144. Each begins and ends in a point, and none crosses over
{
    KitEffectDef row = {width: 0.4, durationMs: 1000};
    Visual v = {row: &row, size: 1, light: 1};
    v.path = [Vec3(0, 0, 0), Vec3(1, 0, 0), Vec3(2, 0, 0), Vec3(3, 0, 1), Vec3(3, 1, 1), Vec3(3, 2, 1)];
    v.hands = [up, up, up, Vec3(-1, 0, 0), Vec3(-1, 0, 0), Vec3(-1, 0, 0)];
    v.ages = [0, 0, 0, 0, 0, 0];
    Triangles to;
    const camera = Camera(Vec3(0, 0, 9));
    scar(to, camera, v);
    assert(to.all.length == 144);
    foreach (ref c; to.all)
        assert(c.position.x < 2.01f || c.position.x > 2.98f);
    // The last step of the floor: both its last corners are the same place
    assert(length(to.all[54 + 2].position - Vec3(2, 0, 0)) < 1e-3 && length(to.all[54 + 5].position - Vec3(2, 0, 0)) < 1e-3);
}

version (unittest)
{
    import engine.client.view.bladelight : turned;
    import engine.client.view.kits : KitEffectDef;
    import engine.game.collision : Triangle;
    import std.math : isClose;

    /// A floor of twenty yards, and a wall two yards before the middle that is small, as most walls and pillars of the maps are.
    private CollisionMap room()
    {
        Triangle floor = {a: Vec3(-10, -10, 0), b: Vec3(10, -10, 0), c: Vec3(10, 10, 0)}, other = {a: Vec3(-10, -10, 0), b: Vec3(10, 10, 0), c: Vec3(-10, 10, 0)};
        Triangle wall = {a: Vec3(2, -10, -1), b: Vec3(2, 10, -1), c: Vec3(2, 0, 20), small: true};
        return new CollisionMap([floor, other, wall], null);
    }
}

unittest // Before the wall the cut is in the wall, 0.05 before it. To the side it is on the floor under the end of the light, at 1.5 and 1 more, in steps of 10 degrees.
// The way back, a third as fast, is not of it
{
    KitEffectDef row = {length: 1.5, travel: 1, riseMs: 200, durationMs: 1000};
    auto map = room();
    Visual v = {row: &row};
    const ahead = turned(0), aside = turned(90);
    burn(v, ahead, map);
    assert(v.path.length == 1 && length(v.path[0] - Vec3(1.95, 0, 1)) < 1e-3 && abs(v.hands[0].x + 1) < 1e-3);
    // Thirty degrees down from a chest at 1 the floor is 2 yards away, 1.73205 to the side. The cut lies on it and not under it
    v = Visual(&row);
    Points low = turned(-90);
    low.ahead = Vec3(0, -0.8660254f, -0.5f);
    burn(v, low, map);
    assert(length(v.path[0] - Vec3(0, -1.73205, 0.05)) < 2e-3 && v.hands[0].z.isClose(1, 1e-3));
    v = Visual(&row);
    foreach (degrees; [90, 120, 150, 180, 170, 160])
    {
        const body_ = turned(degrees);
        burn(v, body_, map);
        v.age += 10;
    }
    assert(v.path.length == 10 && length(v.path[0] - Vec3(0, 2.5, 0.05)) < 1e-3 && length(v.path[9] - Vec3(-2.5, 0, 0.05)) < 1e-3);
    assert(v.hands[9].z.isClose(1));
    // Ten degrees at 2.5 yards are 0.4358: of nine such steps two are at most a yard long
    row.trailLength = 1;
    v = Visual(&row);
    foreach (degrees; [90, 120, 150, 180])
    {
        const body_ = turned(degrees);
        burn(v, body_, map);
        v.age += 10;
    }
    assert(v.path.length == 3 && length(v.path[2] - Vec3(-2.5, 0, 0.05)) < 1e-3);
    v = Visual(&row);
    v.age = 201;
    burn(v, aside, map);
    assert(!v.path.length);
}
