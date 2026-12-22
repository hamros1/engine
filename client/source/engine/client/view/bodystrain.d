/// What effort and blows do to a body, over the clip that it plays: it sinks and draws back while something is wound up,
/// goes through with a strike, and gives way when it is hit. Only a picture: the place that counts never moves.
module engine.client.view.bodystrain;

import engine.client.view.bentpose : Bend;
import engine.client.view.moves : kept, Moves;
import engine.client.view.showing : Showing;
import engine.core.math : normalized, Quat, Vec3;
import engine.core.table : Key, Numbered, Optional, Ref, Table;
import engine.game.defs : SpellDef, SpellId;
import engine.game.events : Damaged, landed, SpellLanded;
import engine.game.unit : UnitId;
import std.algorithm : clamp, max, min, remove;
import std.math : PI, sin;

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
    float widen = 0;            /// hit: as in visual_kits, for the two
    uint widenMs, blackMs;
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

    /// The row with the highest share that the blow of a spell reaches.
    const(BodyStrainDef)* reaction(const ref Damaged blow, float share) const
    {
        const(BodyStrainDef)* found;
        if (!blow.periodic && blow.outcome.landed && blow.amount > 0 && blow.spell)
            foreach (ref row; rows)
                if (row.effort == Effort.hit && row.share <= share && (!found || row.share > found.share))
                    found = &row;
        return found;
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

/// How far something bends a body, with lean and slide as ways.
private struct Give
{
    float sink = 0, twist = 0;
    Vec3 lean, slide;

pure nothrow @nogc @safe:

    Give times(float much) const { return Give(sink * much, twist * much, lean * much, slide * much); }
    Give plus(Give b) const { return Give(sink + b.sink, twist + b.twist, lean + b.lean, slide + b.slide); }
}

/// One row on its way there and back. It never leaps: a new one begins from where the last one has the body.
private struct Swell
{
    const(BodyStrainDef)* row;
    private Give from, most;
    private float ms = 0;

pure nothrow @nogc @safe:

    Give now() const
    {
        if (!row)
            return Give.init;
        const much = swell(*row, ms);
        return ms < row.riseMs ? from.times(1 - much).plus(most.times(much)) : most.times(much);
    }

    void start(const(BodyStrainDef)* next, Vec3 way)
    {
        from = now;
        row = next;
        most = Give(row.sink, row.twist, way * row.lean, way * row.back);
        ms = 0;
    }

    bool rising() const { return row && ms < row.riseMs; }
    bool falling() const { return row && ms >= row.riseMs + row.holdMs; }

    /// Back from wherever it is.
    void letGo()
    {
        if (!row || ms >= row.riseMs + row.holdMs)
            return;
        most = now;
        ms = row.riseMs + row.holdMs;
    }

    void advance(float seconds)
    {
        ms += seconds * 1000;
        if (row && ms >= row.riseMs + row.holdMs + row.fallMs)
            row = null;
    }
}

/// The efforts of one unit.
struct BodyStrain
{
    private const(BodyStrainDef)* wind, waiting;
    private Swell strike, hit;      /// the strike's ways are against the hips, those of a blow in the world
    private float progress = 0, tension = 0, clock = 0;
    private bool winding;
    private uint number, waitsFor;  /// of the strike that it goes with, and of one in the queue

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
        if (!row || !number)
            return;
        waiting = row;
        waitsFor = number;
    }

    /// A lighter blow does not show until a heavier one has begun to let go. Returns the same row.
    const(BodyStrainDef)* struck(const(BodyStrainDef)* row, Vec3 way) @safe
    {
        if (row && !(hit.row && hit.row.share > row.share && !hit.falling))
            hit.start(row, normalized(Vec3(way.x, way.y, 0), Vec3(1, 0, 0)));
        return row;
    }

    /// The numbers of the strike that its body shows and of the one in the queue, or 0.
    void advance(const Showing unit, const uint[2] strikes, float seconds) @safe
    {
        if (!unit.alive)
            this = BodyStrain.init;
        enum letGoMs = 60;              // ours: the wind-up snaps into the strike
        clock += seconds;
        tension = winding ? progress * (2 - progress) : max(0, tension - seconds * 1000 / letGoMs);
        if (!winding && !tension)
            wind = null;
        winding = false;
        if (waiting && waitsFor == strikes[0])
        {
            strike.start(waiting, Vec3(1, 0, 0));
            number = waitsFor;
            waiting = null;
        }
        else if (waiting && waitsFor != strikes[1])
            waiting = null;             // refused in the queue
        // Cancelled, over or replaced. And whoever runs does not stand in the end pose.
        if (number != strikes[0] || !strike.rising && (unit.velocity.x != 0 || unit.velocity.y != 0))
            strike.letGo();
        strike.advance(seconds);
        hit.advance(seconds);
    }

    Bend bend(float hips) const @safe
    {
        const blow = hit.now, here = Quat.around(Vec3(0, 0, 1), -hips);
        auto all = strike.now;
        if (wind)
        {
            all = all.plus(Give(wind.sink, wind.twist, Vec3(wind.lean, 0, 0)).times(tension));
            all.twist += wind.tremble * clamp((progress - 0.8f) * 5, 0, 1) * tension * sin(clock * 2 * PI * 17);      // ours, 17 a second
        }
        const lean = all.lean + here.rotate(blow.lean);
        return Bend(all.sink + blow.sink, all.twist + blow.twist, lean.x, lean.y, here.rotate(blow.slide));
    }
}

/// The damage of a spell comes at once, its contact when the picture gets there. A body gives way when both are here.
struct Blows
{
    Damaged[] due;
    private SpellLanded[] contacts;

    void hear(const Damaged blow)
    {
        due = due.remove!(old => old.source == blow.source && old.target == blow.target && old.spell == blow.spell);
        due ~= blow;
    }

    void hear(const SpellLanded contact) { contacts ~= contact; }

    void arrange(const Moves moves)
    {
        due = kept(due, moves);
        foreach (ref contact; contacts)
        {
            contact.caster = moves.now(contact.caster);
            contact.target = moves.now(contact.target);
        }
        contacts = contacts.remove!(c => !c.caster || !c.target);
    }

    /// Once a frame. A contact whose damage did not come with it, or before it, has none.
    Damaged[] take()
    {
        Damaged[] landed;
        foreach (contact; contacts)
            foreach (i, blow; due)
                if (blow.source == contact.caster && blow.target == contact.target && blow.spell == contact.spell)
                {
                    landed ~= blow;
                    due = due.remove(i);
                    break;
                }
        contacts = null;
        return landed;
    }
}

version (unittest) import std.math : abs;

unittest // A wind-up grows and is gone 60 ms after its end. A blow from the front pushes back, whichever way the body points.
{
    BodyStrainDef wind = {sink: 0.2, twist: -30}, heavy = {share: 10, lean: 20, back: 0.5, riseMs: 100, fallMs: 100}, light = {lean: 5, riseMs: 100, fallMs: 100};
    BodyStrain one;
    one.tense(&wind, 0.5);
    one.advance(Showing(), [0, 0], 0.016);
    assert(abs(one.bend(0).sink - 0.15) < 1e-5 && abs(one.bend(0).twist + 22.5) < 1e-4);
    foreach (_; 0 .. 4)
        one.advance(Showing(), [0, 0], 0.016);
    assert(!one.bend(0).any);
    one.struck(&heavy, Vec3(0, -3, 0));
    one.struck(&light, Vec3(0, 3, 0));
    one.advance(Showing(), [0, 0], 0.1);
    const facing = one.bend(PI / 2);        // it looks along y, and the blow comes from there
    assert(abs(facing.forward + 20) < 1e-3 && abs(facing.shift.x + 0.5) < 1e-4 && abs(facing.shift.y) < 1e-4);
    // The same again while it is there goes on from there: no step back.
    one.struck(&heavy, Vec3(0, -3, 0));
    foreach (_; 0 .. 5)
    {
        one.advance(Showing(), [0, 0], 0.02);
        assert(abs(one.bend(PI / 2).shift.x + 0.5) < 1e-4);
    }
    one.advance(Showing(), [0, 0], 0.11);
    assert(!one.bend(0).any);
}

unittest // A strike that waits in the queue strains nobody until it begins. Cancelled, it goes back from where it is.
{
    BodyStrainDef row = {twist: 20, riseMs: 50, holdMs: 100, fallMs: 50};
    BodyStrain one;
    one.strikes(&row, 4);
    one.advance(Showing(), [3, 4], 0.05);
    assert(!one.bend(0).any);
    one.advance(Showing(), [4, 0], 0.025);
    assert(abs(one.bend(0).twist - 15) < 1e-4);         // half way: 1 less a quarter
    one.advance(Showing(), [0, 0], 0);
    assert(abs(one.bend(0).twist - 15) < 1e-4);
    one.advance(Showing(), [0, 0], 0.025);
    assert(abs(one.bend(0).twist - 7.5) < 1e-4);
    one.advance(Showing(), [0, 0], 0.026);
    assert(!one.bend(0).any);

    one.strikes(&row, 6);
    one.advance(Showing(), [5, 0], 0.01);               // refused in the queue
    one.advance(Showing(), [6, 0], 0.05);
    assert(!one.bend(0).any);
}

unittest // Running: the way there takes its 50 ms, and only the hold is left out.
{
    BodyStrainDef row = {twist: 20, riseMs: 50, holdMs: 100, fallMs: 50};
    BodyStrain one;
    Showing runs = {velocity: Vec3(7, 0, 0)};
    one.strikes(&row, 4);
    one.advance(runs, [4, 0], 0.025);
    assert(abs(one.bend(0).twist - 15) < 1e-4);
    one.advance(runs, [4, 0], 0.025);
    assert(abs(one.bend(0).twist - 20) < 1e-4);
    one.advance(runs, [4, 0], 0.025);
    assert(abs(one.bend(0).twist - 10) < 1e-3);
}

unittest // Damage waits for its contact, a contact does not wait for damage, and the newest damage of a spell counts.
{
    const one = UnitId(1), two = UnitId(2);
    Blows blows;
    Damaged early = {source: one, target: two, spell: SpellId(7), amount: 5}, late = {source: one, target: two, spell: SpellId(7), amount: 9};
    blows.hear(SpellLanded(one, two, SpellId(7)));
    assert(!blows.take.length);
    blows.hear(early);
    blows.hear(late);
    assert(!blows.take.length);
    blows.hear(SpellLanded(one, two, SpellId(7)));
    const taken = blows.take;
    assert(taken.length == 1 && taken[0].amount == 9 && !blows.due.length);
    // The second unit becomes the first between contact and picture. The first is gone, so its blow is too.
    Damaged back = {source: two, target: one, spell: SpellId(7), amount: 3}, own = {source: two, target: two, spell: SpellId(7), amount: 4};
    blows.hear(back);
    blows.hear(own);
    blows.hear(SpellLanded(two, one, SpellId(7)));
    blows.hear(SpellLanded(two, two, SpellId(7)));
    blows.arrange(Moves([two]));
    const stays = blows.take;
    assert(stays.length == 1 && stays[0].target == one && stays[0].amount == 4);
}

unittest // By how much of all health: 4.9, 5 and 10 percent. A tick and an ordinary attack bend nobody.
{
    const Strains strains = {rows: [{effort: Effort.hit, lean: 1}, {effort: Effort.hit, share: 5, lean: 2}, {effort: Effort.hit, share: 10, lean: 3},
        {effort: Effort.strike, spell: SpellId(7), speed: 2, poseMs: 150}]};
    Damaged blow = {spell: SpellId(7), amount: 10};
    assert(strains.reaction(blow, 4.9).lean == 1 && strains.reaction(blow, 5).lean == 2 && strains.reaction(blow, 30).lean == 3);
    assert(strains.snap(SpellId(7)) == Snap(2, 150) && strains.snap(SpellId(8)) == Snap.init);
    blow.periodic = true;
    assert(!strains.reaction(blow, 30));
    blow.periodic = false;
    blow.spell = SpellId.init;
    assert(!strains.reaction(blow, 30));
}
