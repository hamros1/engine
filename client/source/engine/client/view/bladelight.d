/// A blade of light, the fan that it leaves behind, the sparks where it is stopped, and the cut that it burns into the ground or a wall. Kuwabara's Spirit Sword,
/// Yu Yu Hakusho, is the counterpart: light out of a fist that never stands quite still. Flat colours and hard edges as in drawn.d. Every shape and factor here is ours.
module engine.client.view.bladelight;

import engine.client.view.attachments : Points;
import engine.client.view.drawn : band, ribbon, strip;
import engine.client.view.kits : Kind, KitEffectDef;
import engine.client.view.matter : chance, smooth;
import engine.client.view.visuals : Visual, Visuals;
import engine.core.math : cross, dot, length, lerp, normalized, Vec3;
import engine.game.collision : CollisionMap;
import engine.game.events : Damaged, Outcome;
import engine.scene.effects : drawnSolid, Triangles;
import engine.scene.frame : Camera, Flare;
import std.algorithm : clamp, max, min, remove;
import std.math : cos, PI, sin, sqrt;

private enum up = Vec3(0, 0, 1);

/// Where the blade ends: that of the weapon in the hand, or, if the row has a length, so many yards of light out of the fist. That one points
/// so many degrees upwards as the row spreads it, and lies along the floor rather than under it.
Vec3 tipOf(const ref Points body_, const ref KitEffectDef row) pure nothrow @nogc @safe
{
    if (!row.length)
        return body_.tip;
    Vec3 way = body_.ahead;
    if (row.spread)
        way = normalized(way * cos(row.spread * float(PI) / 180) + up * sin(row.spread * float(PI) / 180));
    const least = (body_.feet.z + 0.15f - body_.hand.z) / row.length;
    if (way.z < least && least < 1)
        way = normalized(Vec3(way.x, way.y, 0), Vec3(1, 0, 0)) * sqrt(1 - least * least) + up * least;
    return body_.hand + way * row.length;
}

/// From 0 to 1: how much of a blade is there that comes, stays and goes.
float grownOf(const ref KitEffectDef row, float age) pure nothrow @nogc @safe
{
    const come = row.riseMs ? age / row.riseMs : 1, go = row.fallMs ? (row.durationMs - age) / row.fallMs : 1;
    return clamp(min(come, go), 0f, 1f);
}

/// The blade itself: a white core and a coloured edge that flares, drawn anew sixteen times a second.
void blade(ref Triangles to, const ref Camera camera, const ref KitEffectDef row, const ref Points body_, float grown, float light, float clock)
{
    enum parts = 7;
    if (grown <= 0.02f)
        return;
    const from = body_.hand, end = lerp(from, tipOf(body_, row), grown);
    const drawing = cast(uint)(clock * 16) * 8;
    Vec3[parts + 1] at;
    float[parts + 1] wide, core;
    foreach (i; 0 .. parts + 1)
    {
        const t = float(i) / parts, taper = t < 0.72f ? 0.75f + 0.35f * t : (1 - t) / 0.28f;
        at[i] = lerp(from, end, t);
        core[i] = row.width * 0.5f * taper;
        wide[i] = i == parts ? 0 : row.width * taper * (0.85f + 0.45f * chance(drawing + i, 81)) + 0.03f;
    }
    ribbon(to, camera, at, wide, 1, row.edgeColour * (light / 255));
    ribbon(to, camera, at, core, 1, row.colour * (light / 255));
}

/// Remembers where the blade was in this picture, for as long as the swing is gathered.
void gather(ref Visual v, const ref Points body_)
{
    const tip = tipOf(body_, *v.row);
    if (v.row.riseMs && v.age > v.row.riseMs || tip == body_.hand || !goesOn(v, tip, 0.02f, length(tip - body_.hand)))
        return;
    v.path ~= tip;
    v.hands ~= body_.hand;
    v.ages ~= v.age;
}

/// Is this place of the swing? Where the arm has only reached back, by less than so many yards, the swing begins again.
private bool goesOn(ref Visual v, Vec3 at, float step, float whole)
{
    const n = v.path.length;
    if (n && length(at - v.path[n - 1]) < step)
        return false;
    if (n < 2 || dot(at - v.path[n - 1], v.path[n - 1] - v.path[n - 2]) >= 0)
        return true;
    if (runOf(v) < whole)
    {
        v.path = v.hands = null;
        v.ages = null;
    }
    return true;
}

private float runOf(const ref Visual v)
{
    float run = 0;
    foreach (i; 1 .. v.path.length)
        run += length(v.path[i] - v.path[i - 1]);
    return run;
}

/// The crescent behind a swing: white and full where the blade is, then its colour, and behind that a torn point. It shrinks outwards, and one sees through it
/// where it lies before a body.
void fan(ref Triangles to, const ref Camera camera, const ref Visual v, const ref Points owner, const ref Points other)
{
    enum steps = 4, across = 3;
    const row = v.row;
    const n = v.path.length;
    if (n < 2)
        return;
    const Vec3 white = row.colour * (v.light / 255), own = row.edgeColour * (v.light / 255), pale = lerp(own, white, 0.45f);
    const lasts = float(max(1u, row.fallMs));
    const many = (n - 1) * steps;
    const seen = Seen(camera, owner, other);
    Vec3[across + 1][3][2] at;              // of this place and of the one before: white, pale and in its own colour, from the outside in
    float[across + 1][3][2] thick;
    foreach (k; 0 .. many + 1)
    {
        const i = min(k / steps, n - 2);
        const float t = float(k - i * steps) / steps, front = float(k) / many;
        const age = clamp((v.age - lerp(v.ages[i], v.ages[i + 1], t)) / lasts, 0f, 1f);
        const hand = through(v.hands, i, t), way = normalized(through(v.path, i, t) - hand, up);
        const reach = lerp(length(v.path[i] - v.hands[i]), length(v.path[i + 1] - v.hands[i + 1]), t) * v.size;
        // Drawn by hand: the older a place, the more is torn from it, in strokes of a few steps
        const torn = (1 - front) * 0.85f * chance(cast(uint) k / 3 + v.owner.value * 57, 84);
        const wide = 0.94f * smooth(min(1f, front / 0.55f)) * (1 - age * age) * (1 - torn);
        const float[4] ends = [0, wide * clamp(1.15f - 2.6f * (1 - front) - 1.6f * age, 0f, 1f), wide * clamp(1.5f - 1.7f * (1 - front) - 1.3f * age, 0f, 1f), wide];
        const Vec3 tip = hand + way * (reach * (1 - 0.12f * torn));
        const b = k % 2, a = 1 - b;
        foreach (part; 0 .. 3)
        {
            foreach (j; 0 .. across + 1)
            {
                at[b][part][j] = tip - way * (reach * lerp(ends[part], ends[part + 1], float(j) / across));
                thick[b][part][j] = row.relief && seen.hidden(at[b][part][j]) ? row.relief : 1;
            }
            if (!k || ends[part + 1] - ends[part] < 0.005f && length(at[a][part][0] - at[a][part][across]) < 0.01f)
                continue;
            const colour = part == 0 ? &white : part == 1 ? &pale : &own;
            foreach (j; 0 .. across)
            {
                const sees = min(thick[a][part][j], thick[a][part][j + 1], thick[b][part][j], thick[b][part][j + 1]);
                strip(to, at[a][part][j], at[a][part][j + 1], at[b][part][j], at[b][part][j + 1], *colour, sees < 1 ? sees : drawnSolid);
            }
        }
    }
}

/// Two bodies as whoever looks sees them. A fan asks for a thousand places, so what does not change is worked out once.
private struct Seen
{
    enum float half = 0.42f;                // so wide is a body to each side, ours
    Vec3 eye;
    Vec3[8] parts;                          // from the eye, four of each body
    float[8] squared;

    this(const ref Camera camera, const ref Points one, const ref Points other)
    {
        eye = camera.position;
        foreach (i; 0 .. 8)
        {
            const body_ = i < 4 ? &one : &other;
            parts[i] = lerp(body_.feet + up * 0.3f, body_.head, (i % 4) / 3f) - eye;
            squared[i] = dot(parts[i], parts[i]);
        }
    }

    /// Does this place lie before one of them?
    bool hidden(const ref Vec3 at) const pure nothrow @nogc
    {
        const x = at.x - eye.x, y = at.y - eye.y, z = at.z - eye.z;
        const far = x * x + y * y + z * z;
        foreach (i, ref part; parts)
        {
            const along = part.x * x + part.y * y + part.z * z;         // times how far the place is
            if (along > far && squared[i] * far - along * along < half * half * far)
                return true;
        }
        return false;
    }
}

/// Catmull and Rom's curve from place i to the next.
private Vec3 through(const(Vec3)[] path, size_t i, float t)
{
    const a = path[i], b = path[i + 1];
    const before = i ? path[i - 1] : a + (a - b), after = i + 2 < path.length ? path[i + 2] : b + (b - a);
    const start = (b - before) / 2, end = (after - a) / 2;
    return lerp(a, b, t * t * (3 - 2 * t)) + (start * (1 - t) - end * t) * (t * (1 - t));
}

/// Drops of light that fly off and fall, each a curved stroke that becomes thinner. The first ones are broad, as anime draws them.
void sparks(ref Triangles to, const ref Camera camera, const ref Visual v)
{
    enum parts = 5;
    const row = v.row;
    const edge = row.edgeColour * (v.light / 255), core = row.colour * (v.light / 255);
    const side = normalized(cross(v.direction, up), Vec3(1, 0, 0)), high = cross(side, v.direction);
    foreach (n; 0 .. row.count)
    {
        const seed = v.owner.value * 97 + n;
        const life = row.durationMs * (0.45f + 0.55f * chance(seed, 71)), share = v.age / life;
        if (share >= 1)
            continue;
        const turn = 2 * float(PI) * chance(seed, 72), tilt = row.spread * (float(PI) / 180) * sqrt(chance(seed, 73));
        const way = v.direction * cos(tilt) + (side * cos(turn) + high * sin(turn)) * sin(tilt);
        const speed = row.speed * (0.35f + 0.65f * chance(seed, 74));
        const broad = n % 5 == 0 ? 2.4f : 1;
        Vec3[parts + 1] at;
        float[parts + 1] wide;
        foreach (i; 0 .. parts + 1)
        {
            const age = max(0f, v.age - row.length / speed * 1000 * broad * (parts - i) / parts) / 1000;
            at[i] = v.origin + way * (speed * age * (1 - 0.6f * age)) - up * (9 * age * age);
            wide[i] = row.width * broad * v.size * (1 - share) * (i ? i == parts ? 0.35f : 1 : 0);
        }
        ribbon(to, camera, at, wide, edge, 0.55f, core);
    }
}

/// Where the blade, and its light so much further on, runs through the ground or a wall. A row can say how long the cut is at most.
void burn(ref Visual v, const ref Points body_, const CollisionMap map)
{
    if (!map || v.done || v.row.riseMs && v.age > v.row.riseMs)
        return;
    const from = body_.chest, tip = tipOf(body_, *v.row), way = normalized(tip - from, body_.ahead);
    const end = from + way * (length(tip - from) + v.row.travel);
    float share = map.freeShare(from, end);
    Vec3 at = lerp(from, end, share), out_ = -way;
    if (share >= 1)                         // nothing before it: down to the floor
    {
        const low = Vec3(end.x, end.y, end.z - 6);
        share = map.freeShare(end, low);
        if (share >= 1)
            return;
        at = lerp(end, low, share);
        out_ = up;
    }
    // The surface, from two more places beside this one
    const x = normalized(cross(out_, abs_(out_.z) > 0.7f ? Vec3(1, 0, 0) : up)), y = cross(out_, x);
    Vec3[2] beside = [at + x * 0.1f, at + y * 0.1f];
    foreach (ref one; beside)
        one = lerp(one + out_ * 0.4f, one - out_ * 0.4f, map.freeShare(one + out_ * 0.4f, one - out_ * 0.4f));
    auto face = normalized(cross(beside[0] - at, beside[1] - at), out_);
    if (dot(face, out_) < 0)
        face = face * -1;
    at += face * 0.05f;
    enum least = 2;
    const n = v.path.length;
    if (!goesOn(v, at, 0.12f, least))
        return;
    v.done = n > 1 && v.path.length && dot(at - v.path[n - 1], v.path[n - 1] - v.path[n - 2]) < 0;      // one sweep in one direction: the way back is not of it
    if (v.done)
        return;
    // Of a longer sweep the end is what stays
    if (v.row.trailLength && runOf(v) > v.row.trailLength)
    {
        v.path = v.path[1 .. $];
        v.hands = v.hands[1 .. $];
        v.ages = v.ages[1 .. $];
    }
    v.path ~= at;
    v.hands ~= face;
    v.ages ~= v.age;
    // Where the arm still reached back the line begins with a hook: what leads away from the end is no part of the cut
    while (v.path.length > 2 && dot(v.path[1] - v.path[0], at - v.path[0]) < 0)
    {
        v.path = v.path[1 .. $];
        v.hands = v.hands[1 .. $];
        v.ages = v.ages[1 .. $];
    }
}

private float abs_(float x) pure nothrow @nogc @safe { return x < 0 ? -x : x; }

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
    enum steps = 3;                         // the places lie close already
    const n = path.length, many = (n - 1) * steps;
    Vec3[2][2] rims, cores;
    foreach (k; 0 .. many + 1)
    {
        const i = min(k / steps, n - 2);
        const float part = float(k - i * steps) / steps, t = float(k) / many;
        const at = through(path, i, part);
        const last = part >= 0.5f ? min(i + 2, n - 1) : i + 1, first = part < 0.5f && i ? i - 1 : i;
        const along = normalized(path[last] - path[first], Vec3(1, 0, 0));
        const across = normalized(cross(along, faces[i]), Vec3(0, 1, 0));
        const taper = sqrt(max(0f, 4 * t * (1 - t))) * (0.75f + 0.5f * chance(cast(uint) k + seed, 83));
        const lift = faces[i] * 0.01f;
        const Vec3 side = across * (wide * taper / 2);
        const b = k % 2, a = 1 - b;
        rims[b][0] = at - side;
        rims[b][1] = at + side;
        cores[b][0] = at + lift - side * 0.5f;
        cores[b][1] = at + lift + side * 0.5f;
        if (!k)
            continue;
        band(to, rims[a][0], rims[a][1], rims[b][0], rims[b][1], rim);
        band(to, cores[a][0], cores[a][1], cores[b][0], cores[b][1], core);
    }
}

unittest // Three places on the floor and three on a wall are two pieces of 2 * 3 steps, 12 corners each: 144. Each begins and ends in a point, and none crosses over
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
    assert(length(to.all[60 + 2].position - Vec3(2, 0, 0)) < 1e-3 && length(to.all[60 + 5].position - Vec3(2, 0, 0)) < 1e-3);
}

/// What a blow gives to its surroundings, if its row lights anything: from the blade itself, or from between the two, so that both faces have it.
void shed(ref Flare[] flares, const ref Visual v, const ref Points owner, const ref Points other)
{
    if (!v.row.lights)
        return;
    const isBlade = v.row.kind == Kind.blade;
    const strength = v.light * (isBlade ? grownOf(*v.row, v.age) : 1 - v.age / v.row.durationMs);
    if (strength > 0.01f)
        flares ~= Flare(isBlade ? lerp(owner.hand, tipOf(owner, *v.row), 0.6f) : lerp(owner.chest, other.chest, 0.5f) + up * 0.4f, v.row.lights, v.row.edgeColour * (strength / 255));
}

/// At its contact: a defence took all of the blow, or more than half of it. That shows on whoever stopped it.
void stopped(Visuals visuals, const Damaged hit)
{
    const isStopped = hit.outcome == Outcome.parry || hit.outcome == Outcome.immune || hit.outcome == Outcome.countered || hit.outcome != Outcome.miss
        && hit.outcome != Outcome.dodge && hit.absorbed > hit.amount;
    const row = visuals.tables.find(hit.spell);
    if (!isStopped || !row.stopped || hit.periodic || !hit.source || !hit.target)
        return;
    // What the blow would have done to the body does not lie over the sparks
    visuals.active = visuals.active.remove!(v => v.row.kit == row.impact && v.age == 0 && v.owner == hit.target && v.other == hit.source);
    visuals.start(row.stopped, hit.target, hit.source);
    if (const pause = visuals.tables.kit(row.stopped).freezeMs)
        foreach (unit; [hit.source, hit.target])
            visuals.stage.animation(unit).freeze(pause);
}

version (unittest)
{
    import engine.game.collision : Triangle;
    import std.algorithm : any;
    import std.math : abs, isClose;

    /// A floor of twenty yards, and a wall two yards before the middle.
    private CollisionMap room()
    {
        Triangle floor = {a: Vec3(-10, -10, 0), b: Vec3(10, -10, 0), c: Vec3(10, 10, 0)}, other = {a: Vec3(-10, -10, 0), b: Vec3(10, 10, 0), c: Vec3(-10, 10, 0)};
        Triangle wall = {a: Vec3(2, -10, -1), b: Vec3(2, 10, -1), c: Vec3(2, 0, 20)};
        return new CollisionMap([floor, other, wall], null);
    }

    private Points turned(float degrees)
    {
        const angle = degrees * float(PI) / 180;
        Points body_ = {hand: Vec3(0, 0, 1), chest: Vec3(0, 0, 1), head: Vec3(0, 0, 1.8), ahead: Vec3(cos(angle), sin(angle), 0)};
        return body_;
    }
}

unittest // A yard and a half of light before a fist at 1.2. Held steeply down it lies along the floor at 0.15: down 1.05, and 1.07121 ahead. A weapon has its own end
{
    KitEffectDef row = {length: 1.5};
    Points body_ = {hand: Vec3(0, 0, 1.2), tip: Vec3(0, 3, 1.2), ahead: Vec3(1, 0, 0)};
    assert(length(tipOf(body_, row) - Vec3(1.5, 0, 1.2)) < 1e-5);
    body_.ahead = Vec3(0.28, 0, -0.96);
    assert(length(tipOf(body_, row) - Vec3(1.07121, 0, 0.15)) < 1e-4);
    row.length = 0;
    assert(tipOf(body_, row) == body_.tip);
}

unittest // It comes in 40 ms and goes in 120 of 420: half there at 20 and at 360
{
    KitEffectDef row = {riseMs: 40, fallMs: 120, durationMs: 420};
    assert(grownOf(row, 0) == 0 && grownOf(row, 20) == 0.5f && grownOf(row, 200) == 1 && grownOf(row, 360) == 0.5f && grownOf(row, 420) == 0);
}

unittest // Before the wall the cut is in the wall, 0.05 before it. To the side it is on the floor under the end of the light, at 1.5 and 1 more. The way back is not of it
{
    KitEffectDef row = {length: 1.5, travel: 1, riseMs: 200, durationMs: 1000};
    auto map = room();
    Visual v = {row: &row};
    const ahead = turned(0), aside = turned(90);
    burn(v, ahead, map);
    assert(v.path.length == 1 && length(v.path[0] - Vec3(1.95, 0, 1)) < 1e-3 && abs(v.hands[0].x + 1) < 1e-3);
    v = Visual(&row);
    foreach (degrees; [90, 120, 150, 180, 150, 120, 210])
    {
        const body_ = turned(degrees);
        burn(v, body_, map);
    }
    assert(v.path.length == 4 && v.done && length(v.path[0] - Vec3(0, 2.5, 0.05)) < 1e-3 && length(v.path[3] - Vec3(-2.5, 0, 0.05)) < 1e-3);
    assert(v.hands[3].z.isClose(1));
    // From 60 to 290 degrees the first step points to 165 and the end lies at 265, more than a right angle: it goes. From 90 on it is 195 and 280, which stays
    v = Visual(&row);
    foreach (degrees; [60, 90, 120, 150, 180, 210, 240, 290])
    {
        const body_ = turned(degrees);
        burn(v, body_, map);
    }
    assert(v.path.length == 7 && length(v.path[0] - Vec3(0, 2.5, 0.05)) < 1e-3);
    v = Visual(&row);
    v.age = 201;
    burn(v, aside, map);
    assert(!v.path.length);
}

unittest // An arm that only reaches back begins again: 30 degrees of 2 yards are 1.04. Behind the blade the crescent is white, at its tail in its own colour, and all of it goes
{
    KitEffectDef row = {length: 2, fallMs: 200, riseMs: 200, durationMs: 400, colour: Vec3(255, 255, 255), edgeColour: Vec3(150, 50, 255)};
    Visual v = {row: &row, size: 1, light: 1};
    foreach (i, degrees; [20, -10, 20, 50, 80, 110])
    {
        v.age = i * 20;
        const body_ = turned(degrees);
        gather(v, body_);
    }
    assert(v.path.length == 4 && v.ages[0] == 40);
    Triangles to;
    const camera = Camera(Vec3(0, 0, 9));
    const end = turned(110);
    fan(to, camera, v, end, end);
    assert(to.all.length);
    foreach (ref corner; to.all)
        assert(abs(corner.position.z - 1) < 1e-5 && length(corner.position - Vec3(0, 0, 1)) < 2.01f);
    bool isWhite(float degrees)
    {
        const body_ = turned(degrees);
        const place = tipOf(body_, row);
        return to.all.any!(c => length(c.position - place) < 0.02f && c.colour.x == 1);
    }
    assert(isWhite(110) && !isWhite(20));
    to.clear();
    v.age = 301;
    fan(to, camera, v, end, end);
    assert(!to.all.length);
}

unittest // From straight above, a place at the height of the head lies before the body, one a yard beside it does not, nor does one under the feet
{
    const camera = Camera(Vec3(0, 0, 9));
    const body_ = turned(0);
    const seen = Seen(camera, body_, body_);
    const Vec3 above = Vec3(0.1, 0, 2), beside = Vec3(1, 0, 2), under = Vec3(0, 0, -1);
    assert(seen.hidden(above) && !seen.hidden(beside) && !seen.hidden(under));
}
