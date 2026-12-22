/// What effort and blows do to a body, over the clip that it plays: it sinks and draws back while something is wound up,
/// goes through with a strike, and gives way when it is hit. Only a picture: the place that counts never moves.
module engine.client.view.bodystrain;

import engine.assets.animation : Bone, BoneRole;
import engine.client.view.bodypose : BodyPose, toMatrices;
import engine.core.math : cross, dot, length, Mat4, normalized, Quat, Vec3;
import engine.client.view.showing : Showing;
import engine.core.table : Key, Numbered, Optional, Ref, Table;
import engine.game.defs : SpellDef, SpellId;
import engine.game.events : Damaged, landed;
import std.algorithm : clamp, max, min;
import std.math : acos, PI, sin, sqrt;

enum Effort : ubyte { windUp, strike, hit }

/// Angles in degrees. Ours.
@Table("body_strains") struct BodyStrainDef
{
    @Key @Numbered uint id;
    Effort effort;
    @Optional @Ref!SpellDef SpellId spell;      /// whose wind-up or strike. A blow has none
    float share = 0;            /// hit: from so many percent of all health on
    float sink = 0;             /// yards that the hips go down. The feet stay
    float twist = 0;            /// of the shoulders to the left
    float lean = 0;             /// forward, or for a blow the way that it goes
    float back = 0;             /// hit: yards that the whole body slides the way of the blow
    float tremble = 0;          /// windUp: in its last fifth
    float speed = 1;            /// strike: how much faster it goes until it lands
    uint poseMs;                /// strike: how long its end pose stands still
    uint riseMs, holdMs, fallMs;
}

/// How the strike of an ability goes: faster until it lands, then still for a moment in its end pose.
struct Snap
{
    float speed = 1;
    uint poseMs;
}

struct Strains
{
    const(BodyStrainDef)[] rows;

    const(BodyStrainDef)* find(SpellId spell, Effort effort) const
    {
        foreach (ref row; rows)
            if (spell && row.spell == spell && row.effort == effort)
                return &row;
        return null;
    }

    Snap snap(SpellId spell) const
    {
        const row = find(spell, Effort.strike);
        return row ? Snap(row.speed, row.poseMs) : Snap.init;
    }

    /// The row with the highest share that the blow reaches. Only abilities with a strike of their own here have one.
    const(BodyStrainDef)* reaction(const ref Damaged blow, float share) const
    {
        const(BodyStrainDef)* found;
        if (!blow.periodic && blow.outcome.landed && blow.amount > 0 && find(blow.spell, Effort.strike))
            foreach (ref row; rows)
                if (row.effort == Effort.hit && row.share <= share && (!found || row.share > found.share))
                    found = &row;
        return found;
    }
}

/// How the body is bent in one picture, against the way that its hips point.
struct Bend
{
    float sink = 0, twist = 0, forward = 0, aside = 0;      /// aside: to the left
    Vec3 shift;

    bool any() const pure nothrow @nogc @safe
    {
        return sink != 0 || twist != 0 || forward != 0 || aside != 0 || shift != Vec3.init;
    }
}

/// From 0 to 1 and back. The way up slows down, the way back starts slowly.
float swell(const ref BodyStrainDef row, float ms) pure nothrow @nogc @safe
{
    if (ms < row.riseMs)
    {
        const left = 1 - ms / row.riseMs;
        return 1 - left * left;
    }
    const past = ms - row.riseMs - row.holdMs;
    if (past <= 0)
        return 1;
    const left = row.fallMs ? 1 - min(1, past / row.fallMs) : 0;
    return left * left * (3 - 2 * left);
}

/// The efforts of one unit.
struct BodyStrain
{
    private const(BodyStrainDef)* wind, strike, hit;
    private float progress = 0, tension = 0, struckFor = 0, hitFor = 0, clock = 0;
    private bool winding;
    private uint waitsFor;      /// the number of the strike that begins it
    private Vec3 way;           /// of the blow, in the world

    /// Every frame of a wind-up.
    void tense(const(BodyStrainDef)* row, float progress) @safe
    {
        if (!row)
            return;
        wind = row;
        this.progress = progress;
        winding = true;
    }

    void strikes(const(BodyStrainDef)* row, uint number) @safe
    {
        if (row && number)
        {
            strike = row;
            waitsFor = number;
            struckFor = 0;
        }
    }

    /// A light blow does not take the place of a heavy one that still shows.
    void struck(const(BodyStrainDef)* row, Vec3 way) @safe
    {
        if (!row || hit && hit.share > row.share && hitFor < hit.riseMs + hit.holdMs)
            return;
        hit = row;
        hitFor = 0;
        this.way = normalized(Vec3(way.x, way.y, 0), Vec3(1, 0, 0));
    }

    /// Playing is the number of the strike that its body shows.
    void advance(const Showing unit, uint playing, float seconds) @safe
    {
        if (!unit.alive)
        {
            wind = strike = hit = null;
            tension = 0;
        }
        enum letGoMs = 60;              // ours: the wind-up snaps into the strike
        clock += seconds;
        tension = winding ? progress * (2 - progress) : max(0, tension - seconds * 1000 / letGoMs);
        if (!winding && !tension)
            wind = null;
        winding = false;
        if (strike && waitsFor == playing)
            waitsFor = 0;
        else if (strike && !waitsFor)
        {
            struckFor += seconds * 1000;
            // Whoever runs does not stand in the end pose.
            if (unit.velocity.x != 0 || unit.velocity.y != 0)
                struckFor = max(struckFor, strike.riseMs + strike.holdMs);
        }
        if (strike && struckFor >= strike.riseMs + strike.holdMs + strike.fallMs)
            strike = null;
        hitFor += seconds * 1000;
        if (hit && hitFor >= hit.riseMs + hit.holdMs + hit.fallMs)
            hit = null;
    }

    Bend bend(float hips) const @safe
    {
        Bend bend;
        void add(const ref BodyStrainDef row, float much)
        {
            bend.sink += row.sink * much;
            bend.twist += row.twist * much;
        }
        if (wind)
        {
            add(*wind, tension);
            bend.forward += wind.lean * tension;
            bend.twist += wind.tremble * clamp((progress - 0.8f) * 5, 0, 1) * tension * sin(clock * 2 * PI * 17);      // ours, 17 a second
        }
        if (strike && !waitsFor)
        {
            const much = swell(*strike, struckFor);
            add(*strike, much);
            bend.forward += strike.lean * much;
        }
        if (hit)
        {
            const much = swell(*hit, hitFor);
            const here = Quat.around(Vec3(0, 0, 1), -hips).rotate(way);
            add(*hit, much);
            bend.forward += hit.lean * much * here.x;
            bend.aside += hit.lean * much * here.y;
            bend.shift = here * (hit.back * much);
        }
        return bend;
    }
}

/// The two legs of a body: hip, knee and ankle, or nothing where they cannot be found.
struct Legs
{
    int waist = -1;
    int[3][2] chains = [[-1, -1, -1], [-1, -1, -1]];

    this(const Bone[] bones)
    {
        foreach (i, ref bone; bones)
            if (bone.role == BoneRole.waist)
                waist = cast(int) i;
        size_t found;
        foreach (i, ref knee; bones)
        {
            const hip = knee.parent;
            if (found == 2 || waist < 0 || hip < 0 || bones[hip].parent != waist || bones[hip].role == BoneRole.spine || knee.pivot.z >= bones[hip].pivot.z)
                continue;
            foreach (j, ref ankle; bones)
                if (ankle.parent == i && ankle.pivot.z < knee.pivot.z)
                {
                    chains[found++] = [hip, cast(int) i, cast(int) j];
                    break;
                }
        }
    }
}

/// The bones of a bent body. The feet stand where the clip puts them, and the knees make up for the hips.
void bent(const Bone[] bones, const ref Legs legs, const ref BodyPose pose, float spine, float head, const Bend bend, ref Mat4[] matrices)
{
    enum up = Vec3(0, 0, 1);
    enum float degree = PI / 180;
    if (!bend.any)
        return toMatrices(bones, pose, spine, head, matrices);
    // Half of the twist comes from the hips and half from the back. The eyes stay on the enemy.
    const twist = bend.twist * degree;
    const over = Quat.around(Vec3(0, 1, 0), bend.forward * degree) * Quat.around(Vec3(1, 0, 0), -bend.aside * degree);
    const straight = Quat.around(Vec3(0, 1, 0), -bend.forward * degree / 2) * Quat.around(Vec3(1, 0, 0), bend.aside * degree / 2);
    toMatrices(bones, pose, over * Quat.around(up, spine + twist / 2), straight * Quat.around(up, head - twist), matrices);

    Vec3[3][2] was;
    foreach (l, chain; legs.chains)
        if (chain[0] >= 0)
            foreach (i, bone; chain)
                was[l][i] = matrices[bone].transformPoint(bones[bone].pivot);
    const middle = legs.waist < 0 ? Vec3.init : matrices[legs.waist].transformPoint(bones[legs.waist].pivot);
    const whole = Mat4.transform(middle + bend.shift - up * bend.sink, Quat.around(up, twist / 2)) * Mat4.transform(-middle);
    const old = matrices.dup;
    foreach (ref matrix; matrices)
        matrix = whole * matrix;
    const slid = Mat4.transform(bend.shift);
    foreach (l, chain; legs.chains)
    {
        if (chain[0] < 0)
            continue;
        const hip = whole.transformPoint(was[l][0]), foot = was[l][2] + bend.shift;
        const knee = kneeBetween(hip, foot, length(was[l][1] - was[l][0]), length(was[l][2] - was[l][1]), was[l][1] - (was[l][0] + was[l][2]) * 0.5f);
        const thigh = Mat4.transform(hip, turnBetween(was[l][1] - was[l][0], knee - hip)) * Mat4.transform(-was[l][0]);
        const shin = Mat4.transform(knee, turnBetween(was[l][2] - was[l][1], foot - knee)) * Mat4.transform(-was[l][1]);
        foreach (i, ref bone; bones)
        {
            int at = cast(int) i;
            while (at >= 0 && at != chain[0] && at != chain[1] && at != chain[2])
                at = bones[at].parent;
            if (at >= 0)
                matrices[i] = (at == chain[0] ? thigh : at == chain[1] ? shin : slid) * old[i];
        }
    }
}

/// Where the knee is when hip and foot are given. It bends the way that it already does, or forwards.
private Vec3 kneeBetween(Vec3 hip, Vec3 foot, float upper, float lower, Vec3 bends) @safe
{
    const line = foot - hip;
    const far = clamp(length(line), 0.001f, (upper + lower) * 0.9999f);
    const along = normalized(line, Vec3(0, 0, -1));
    const from = clamp((upper * upper - lower * lower + far * far) / (2 * far), -upper, upper);
    const ahead = Vec3(1, 0, 0);
    auto side = bends - along * dot(bends, along);
    if (length(side) < 0.02f)           // ours, yards: a straight leg does not say
        side = side + ahead - along * dot(ahead, along);
    return hip + along * from + normalized(side, ahead) * sqrt(max(0, upper * upper - from * from));
}

private Quat turnBetween(Vec3 a, Vec3 b) @safe
{
    const from = normalized(a), to = normalized(b);
    const axis = cross(from, to);
    return length(axis) < 1e-6f ? Quat.init : Quat.around(normalized(axis), acos(clamp(dot(from, to), -1, 1)));
}

version (unittest)
{
    import std.math : abs;

    /// Hips at 1, knees at 0.5, slightly in front, and feet on the ground. The spine beside the legs, and a head.
    private Bone[] figure()
    {
        return [Bone(-1, Vec3(0, 0, 1), BoneRole.waist), Bone(0, Vec3(0, 0, 1.1), BoneRole.spine), Bone(1, Vec3(0, 0, 1.6), BoneRole.head),
            Bone(0, Vec3(0, 0.1, 1)), Bone(3, Vec3(0.05, 0.1, 0.5)), Bone(4, Vec3(0, 0.1, 0)),
            Bone(0, Vec3(0, -0.1, 1)), Bone(6, Vec3(0.05, -0.1, 0.5)), Bone(7, Vec3(0, -0.1, 0))];
    }

    private Vec3[] standing(const Bend bend)
    {
        const bones = figure;
        const legs = Legs(bones);
        BodyPose pose;
        pose.joints.length = bones.length;
        Mat4[] matrices;
        bent(bones, legs, pose, 0, 0, bend, matrices);
        Vec3[] at;
        foreach (i, ref bone; bones)
            at ~= matrices[i].transformPoint(bone.pivot);
        return at;
    }
}

unittest // A quarter yard down: the hips sink, the feet stay, the bones keep their length and the knees go forward.
{
    const legs = Legs(figure);
    assert(legs.waist == 0 && legs.chains == [[3, 4, 5], [6, 7, 8]]);
    const at = standing(Bend(0.25));
    assert(abs(at[0].z - 0.75) < 1e-4 && abs(at[2].z - 1.35) < 1e-4);
    foreach (side; [3, 6])
    {
        assert(length(at[side + 2] - figure[side + 2].pivot) < 1e-3);
        assert(abs(length(at[side + 1] - at[side]) - length(figure[side + 1].pivot - figure[side].pivot)) < 1e-3);
        assert(at[side + 1].x > 0.3);
    }
}

unittest // Twisting turns the hips by half of it and moves no foot. A slide takes the feet along. Leaning forward puts the head in front.
{
    const turned = standing(Bend(0.1, 60));
    assert(length(turned[5] - figure[5].pivot) < 1e-3 && length(turned[8] - figure[8].pivot) < 1e-3);
    assert(abs(turned[3].x + 0.1 * sin(PI / 6)) < 1e-4);        // the left hip goes back
    const slid = standing(Bend(0, 0, 0, 0, Vec3(-0.5, 0, 0)));
    assert(abs(slid[5].x + 0.5) < 1e-3 && abs(slid[0].x + 0.5) < 1e-3);
    assert(standing(Bend(0, 0, 30))[2].x > 0.2 && standing(Bend(0, 0, 0, 30))[2].y > 0.2);
}

unittest // A wind-up grows and is gone 60 ms after its end. A blow from the front pushes back, whichever way the body points.
{
    BodyStrainDef wind = {sink: 0.2, twist: -30}, heavy = {share: 10, lean: 20, back: 0.5, riseMs: 100, fallMs: 100}, light = {lean: 5, riseMs: 100, fallMs: 100};
    BodyStrain one;
    one.tense(&wind, 0.5);
    one.advance(Showing(), 0, 0.016);
    assert(abs(one.bend(0).sink - 0.15) < 1e-5 && abs(one.bend(0).twist + 22.5) < 1e-4);
    foreach (_; 0 .. 4)
        one.advance(Showing(), 0, 0.016);
    assert(!one.bend(0).any);
    one.struck(&heavy, Vec3(0, -3, 0));
    one.struck(&light, Vec3(0, 3, 0));
    one.advance(Showing(), 0, 0.1);
    const facing = one.bend(PI / 2);        // it looks along y, and the blow comes from there
    assert(abs(facing.forward + 20) < 1e-3 && abs(facing.shift.x + 0.5) < 1e-4 && abs(facing.shift.y) < 1e-4);
    one.advance(Showing(), 0, 0.11);
    assert(!one.bend(0).any);
}

unittest // A strike that waits in the queue strains nobody until it begins.
{
    BodyStrainDef row = {twist: 20, riseMs: 50, holdMs: 100, fallMs: 50};
    BodyStrain one;
    one.strikes(&row, 4);
    one.advance(Showing(), 3, 0.05);
    assert(!one.bend(0).any);
    one.advance(Showing(), 4, 0.016);
    one.advance(Showing(), 4, 0.05);
    assert(abs(one.bend(0).twist - 20) < 1e-4);
    Showing runs = {velocity: Vec3(7, 0, 0)};
    one.advance(runs, 4, 0.025);                    // straight to the way back, 25 ms of 50: half
    one.advance(runs, 4, 0.025);
    assert(abs(one.bend(0).twist - 10) < 1e-3);
}

unittest // By how much of all health: 4.9, 5 and 10 percent. A tick, a miss and an ability without a row bend nobody.
{
    const Strains strains = {rows: [{effort: Effort.hit, lean: 1}, {effort: Effort.hit, share: 5, lean: 2}, {effort: Effort.hit, share: 10, lean: 3},
        {effort: Effort.strike, spell: SpellId(7), speed: 2, poseMs: 150}]};
    Damaged blow = {spell: SpellId(7), amount: 10};
    assert(strains.reaction(blow, 4.9).lean == 1 && strains.reaction(blow, 5).lean == 2 && strains.reaction(blow, 30).lean == 3);
    assert(strains.snap(SpellId(7)) == Snap(2, 150) && strains.snap(SpellId(8)) == Snap.init);
    blow.periodic = true;
    assert(!strains.reaction(blow, 30));
    blow.periodic = false;
    blow.spell = SpellId(8);
    assert(!strains.reaction(blow, 30));
}
