/// How a class carries its weight, and what an aura of its own makes of that: the body follows the feet a little late, and slides on
/// when they stop. Only a picture: the feet and the place that counts are never late.
module engine.client.view.bearing;

import engine.client.sounds : SoundDef, SoundId;
import engine.client.view.bentpose : Bend;
import engine.client.view.fighter : Side;
import engine.client.view.showing : Showing;
import engine.client.view.stage : Stage;
import engine.core.math : length, normalized, Quat, Vec3;
import engine.core.table : Key, Numbered, Optional, Ref, Table;
import engine.game.defs : ClassDef, ClassId, SpellDef, SpellId;
import engine.game.unit : Medium, Unit, UnitId;
import engine.game.world : World;
import std.algorithm : any, max, min;
import std.math : exp, PI, sin;

/// All ours. A class without a row stands as its clips have it.
@Table("class_bearings") struct ClassBearingDef
{
    @Key @Numbered uint id;
    @Ref!ClassDef ClassId class_;
    @Optional @Ref!SpellDef SpellId aura;       /// only while it wears this one. The last such row counts, and without one the row that has no aura
    uint weightMs;              /// how long the body takes to follow the feet
    float sink = 0;             /// yards that it stands lower
    float shake = 0;            /// degrees
    float nod = 0;              /// degrees that the head hangs
    @Optional @Ref!SoundDef SoundId step;       /// with each step, beside that of the foot
}

/// What this unit carries itself like now, or null.
const(ClassBearingDef)* bearingOf(return const ClassBearingDef[] rows, const ref Unit unit)
{
    const(ClassBearingDef)* found;
    foreach (ref row; rows)
        if (row.class_ == unit.class_ && (!row.aura || unit.auras.any!(aura => aura.spell == row.aura)))
            found = &row;
    return found;
}

/// Once a picture, before the bodies move. Somebody with a body of their own is not played, and moves like everybody.
package void bear(Stage stage, const World world, const(Side)[] sides, const ClassBearingDef[] rows)
{
    foreach (i, ref unit; world.units)
        stage.carriage(unit.id).bearing.row = sides[i].look ? null : bearingOf(rows, unit);
}

struct Bearing
{
    private enum float most = 9;        /// ours, yards a second: a change of speed beyond that throws the body no farther
    private enum float quickness = 6;   /// ours, a second: how fast it takes on what an aura makes of it

    const(ClassBearingDef)* row;
    private Vec3 off, speed, before;    /// where the hips are against the feet, how fast that changes, and how fast the feet went
    private float sink = 0, shake = 0, nod = 0, clock = 0;

@safe:

    /// The sound of a step, beside that of the foot.
    SoundId step() const { return row ? row.step : SoundId.init; }

    /// The feet have changed their speed at once. What hangs over them swings back without going past them.
    void advance(const Showing unit, bool carried, float seconds)
    {
        clock += seconds;
        const way = Vec3(unit.velocity.x, unit.velocity.y, 0);
        const walks = row && row.weightMs && unit.alive && !carried && unit.medium == Medium.ground;
        if (walks)
        {
            auto change = way - before;
            if (length(change) > most)
                change = normalized(change) * most;
            speed = speed - change;
        }
        before = way;
        const stiff = 3000.0f / (row && row.weightMs ? row.weightMs : 150), fade = exp(-stiff * seconds);
        const pull = speed + off * stiff;
        off = (off + pull * seconds) * fade;
        speed = (speed - pull * (stiff * seconds)) * fade;
        if (!unit.alive)
            off = speed = Vec3.init;

        const share = min(1, quickness * seconds);
        sink += ((row ? row.sink : 0) - sink) * share;
        shake += ((row ? row.shake : 0) - shake) * share;
        nod += ((row ? row.nod : 0) - nod) * share;
    }

    /// Adds itself to how the body is bent. Hips: where they point.
    void add(ref Bend bend, float hips) const
    {
        enum float degreesAYard = 55;       // ours: the breast follows later than the hips
        const here = Quat.around(Vec3(0, 0, 1), -hips).rotate(off);
        if (length(here) > 1e-4f)
        {
            bend.sway = bend.sway + here;
            bend.forward += here.x * degreesAYard;
            bend.aside += here.y * degreesAYard;
        }
        bend.sink += sink;
        bend.nod += nod;
        // Two beats that do not fit each other, so that it never looks like a wave
        bend.twist += shake * sin(clock * 2 * PI * 19);
        bend.aside += shake * 0.6f * sin(clock * 2 * PI * 13.7f);
    }
}

version (unittest) import std.math : abs, E;

unittest // From nothing to 8 yards a second with 150 ms of weight: farthest behind after 50 ms, by 8 / (20 e) = 0.147 yards, at any frame rate. Stopping, as far ahead
{
    const ClassBearingDef row = {weightMs: 150};
    foreach (rate; [60, 120, 240])
    {
        Bearing one = {row: &row};
        Showing runs = {velocity: Vec3(8, 0, 0)};
        float behind = 0;
        foreach (i; 0 .. rate / 20)
        {
            one.advance(runs, false, 1.0f / rate);
            behind = min(behind, one.off.x);
        }
        assert(abs(behind + 8 / (20 * E)) < 1e-4);
        foreach (i; 0 .. rate / 2)
            one.advance(runs, false, 1.0f / rate);
        assert(abs(one.off.x) < 1e-3);
        foreach (i; 0 .. rate / 20)
            one.advance(Showing(), false, 1.0f / rate);
        assert(abs(one.off.x - 8 / (20 * E)) < 1e-3);
        Bend bend;
        one.add(bend, PI);                      // it looks the other way: behind its back
        assert(bend.sway.x < -0.14 && bend.forward < -8);
    }
}

unittest // Nobody who is carried, in the air or without a row sways. A leap of 40 yards a second throws no farther than 9
{
    const ClassBearingDef row = {weightMs: 150};
    Showing flies = {velocity: Vec3(8, 0, 0), medium: Medium.air}, leaps = {velocity: Vec3(40, 0, 0)};
    Bearing air = {row: &row}, thrown = {row: &row}, plain, far = {row: &row};
    air.advance(flies, false, 0.05f);
    thrown.advance(leaps, true, 0.05f);
    plain.advance(leaps, false, 0.05f);
    foreach (one; [air, thrown, plain])
        assert(one.off == Vec3.init);
    far.advance(leaps, false, 0.05f);
    assert(abs(far.off.x + 9 / (20 * E)) < 1e-4);
}

unittest // With heat it goes down slowly and comes up again
{
    const ClassBearingDef cool, hot = {sink: 0.1, nod: 30};
    Bearing one = {row: &hot};
    foreach (_; 0 .. 60)
        one.advance(Showing(), false, 1.0f / 60);
    Bend bend;
    one.add(bend, 0);
    assert(abs(bend.sink - 0.1) < 1e-3 && abs(bend.nod - 30) < 0.1 && bend.sway == Vec3.init);
    one.row = &cool;
    one.advance(Showing(), false, 1.0f / 60);
    bend = Bend.init;
    one.add(bend, 0);
    assert(abs(bend.sink - 0.09) < 1e-3);
}
