/// A blade of light, the fan that it leaves behind, and the sparks where it is stopped. What it burns is in scars.d. Kuwabara's Spirit Sword,
/// Yu Yu Hakusho, is the counterpart: light out of a fist that never stands quite still. Flat colours and hard edges as in drawn.d. Every shape and factor here is ours.
module engine.client.view.bladelight;

import engine.client.view.attachments : Points;
import engine.client.view.drawn : band, ribbon, strip;
import engine.client.view.kits : Kind, KitEffectDef;
import engine.client.view.matter : chance, smooth;
import engine.client.view.swing : between, Held;
import engine.client.view.visuals : Visual, Visuals;
import engine.core.math : cross, dot, length, lerp, normalized, Vec3;
import engine.game.events : Damaged, Outcome;
import engine.scene.effects : drawnSolid, Triangles;
import engine.scene.frame : Camera, Flare;
import std.algorithm : clamp, max, min, remove;
import std.math : abs, cos, PI, sin, sqrt;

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

/// Remembers where the blade was, for as long as the swing is gathered, and only of its last sweep.
void gather(ref Visual v, const ref Points body_)
{
    if (!v.row.riseMs || v.age <= v.row.riseMs)
        v.swing(body_, (ref const Held at) { v.add(at.tip, at.hand, at.age); });
}

/// Every place of the sweep since the last picture. A new sweep begins with nothing.
package void swing(ref Visual v, const ref Points body_, scope void delegate(ref const Held at) add)
{
    const tip = tipOf(body_, *v.row), reach = length(tip - body_.hand);
    if (!reach)
        return;
    const Held now = {hand: body_.hand, way: (tip - body_.hand) * (1 / reach), reach: reach, age: v.age};
    Held from;
    bool isNew;
    const many = v.sweep.follow(now, from, isNew);
    if (isNew)
    {
        v.path = v.hands = null;
        v.ages = null;
        add(from);
    }
    foreach (i; 1 .. many + 1)
    {
        const at = between(from, now, float(i) / many);
        add(at);
    }
}

package void add(ref Visual v, const Vec3 at, const Vec3 hand, float age)
{
    v.path ~= at;
    v.hands ~= hand;
    v.ages ~= age;
}

package float runOf(const ref Visual v)
{
    float run = 0;
    foreach (i; 1 .. v.path.length)
        run += length(v.path[i] - v.path[i - 1]);
    return run;
}

/// The crescent behind a swing: wide, full and white where the blade is, then its colour, and at its tail a torn point. Its edge is the way of the blade's end, and
/// towards the hand it is open. A row can say how long it is at most. One sees through it where it lies before a body.
void fan(ref Triangles to, const ref Camera camera, const ref Visual v, const ref Points owner, const ref Points other)
{
    enum steps = 2, across = 3;
    const row = v.row;
    const n = v.path.length;
    const whole = runOf(v);
    if (n < 2 || whole < 0.1f)
        return;
    const Vec3 white = row.colour * (v.light / 255), own = row.edgeColour * (v.light / 255), pale = lerp(own, white, 0.45f);
    const lasts = float(max(1u, row.fallMs)), most = row.trailLength ? min(row.trailLength, whole) : whole;
    const seen = Seen(camera, owner, other);
    Vec3[across + 1][3][2] at;              // of this place and of the one before: white, pale and in its own colour, from the outside in
    float[across + 1][3][2] thick;
    float run = 0;                          // up to place i
    uint drawn;
    foreach (i; 0 .. n - 1)
    {
        const long_ = length(v.path[i + 1] - v.path[i]);
        foreach (k; 0 .. i + 2 == n ? steps + 1 : steps)
        {
            const float t = float(k) / steps, front = 1 - (whole - run - long_ * t) / most;
            if (front < 0)
                continue;
            const age = clamp((v.age - lerp(v.ages[i], v.ages[i + 1], t)) / lasts, 0f, 1f);
            const hand = lerp(v.hands[i], v.hands[i + 1], t);
            const Vec3 reach = (through(v.path, i, t) - hand) * v.size;
            // Drawn by hand: the older a place, the more is torn from it, in strokes of a few steps
            const torn = (1 - front) * 0.6f * chance(cast(uint)((n - i) * steps - k) / 3 + v.owner.value * 57, 84);
            const wide = 0.8f * front * sqrt(front) * (1 - age * age) * (1 - torn);
            const float[4] ends = [0, wide * clamp(2.2f * front - 1.2f - 1.6f * age, 0f, 1f), wide * clamp(1.9f * front - 0.5f - 1.3f * age, 0f, 1f), wide];
            const b = drawn % 2, a = 1 - b;
            foreach (part; 0 .. 3)
            {
                foreach (j; 0 .. across + 1)
                {
                    at[b][part][j] = hand + reach * (1 - lerp(ends[part], ends[part + 1], float(j) / across));
                    thick[b][part][j] = row.relief && seen.hidden(at[b][part][j]) ? row.relief : 1;
                }
                if (!drawn || ends[part + 1] - ends[part] < 0.005f && length(at[a][part][0] - at[a][part][across]) < 0.01f)
                    continue;
                const colour = part == 0 ? &white : part == 1 ? &pale : &own;
                foreach (j; 0 .. across)
                {
                    const sees = min(thick[a][part][j], thick[a][part][j + 1], thick[b][part][j], thick[b][part][j + 1]);
                    strip(to, at[a][part][j], at[a][part][j + 1], at[b][part][j], at[b][part][j + 1], *colour, sees < 1 ? sees : drawnSolid);
                }
            }
            drawn++;
        }
        run += long_;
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
package Vec3 through(const(Vec3)[] path, size_t i, float t)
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

package void stopped(Visuals visuals, const(Damaged)[] met)
{
    foreach (ref hit; met)
        stopped(visuals, hit);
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
    import std.algorithm : any;

    package Points turned(float degrees)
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

unittest // The arm reaches back from 20 to -10 degrees and strikes as fast to 110: 12 steps of 10 from -10 on. The crescent is white at the blade, its tail is not, it is open
// towards the hand, where nothing is nearer than a fifth of 2 yards, and all of it goes. Of at most 2.1 yards, six steps of 0.3486, nothing is left before 49 degrees
{
    KitEffectDef row = {length: 2, fallMs: 200, riseMs: 200, durationMs: 400, colour: Vec3(255, 255, 255), edgeColour: Vec3(150, 50, 255)};
    Visual v = {row: &row, size: 1, light: 1};
    foreach (i, degrees; [20, -10, 20, 50, 80, 110])
    {
        v.age = i * 20;
        const body_ = turned(degrees);
        gather(v, body_);
    }
    assert(v.path.length == 13 && v.ages[0] == 20);
    Triangles to;
    const camera = Camera(Vec3(0, 0, 9));
    const end = turned(110);
    fan(to, camera, v, end, end);
    assert(to.all.length);
    foreach (ref corner; to.all)
    {
        const far = length(corner.position - Vec3(0, 0, 1));
        assert(abs(corner.position.z - 1) < 1e-5 && far < 2.01f && far > 0.39f);
    }
    bool has(float degrees, bool isWhite)
    {
        const body_ = turned(degrees);
        const place = tipOf(body_, row);
        return to.all.any!(c => length(c.position - place) < 0.02f && (c.colour.x == 1 || !isWhite));
    }
    assert(has(110, true) && !has(0, true) && has(0, false));
    to.clear();
    row.trailLength = 2.1;
    fan(to, camera, v, end, end);
    assert(has(110, true) && has(60, false) && !has(40, false));
    to.clear();
    v.age = 320;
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
