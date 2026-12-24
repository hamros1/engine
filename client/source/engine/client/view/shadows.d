/// What rises behind somebody who stands still for a while, because of what they have done: the body of another, dark and seen through. Never in a match, gone
/// with the first step, blow or cast, and only behind the nearest few. Only a picture. All numbers are ours.
module engine.client.view.shadows;

import engine.client.view.bodypose : BodyPose, sample, toMatrices;
import engine.client.view.fighter : Fighter;
import engine.client.view.motions : Motion;
import engine.client.view.moves : Moves;
import engine.client.view.presentation : Presentation;
import engine.core.math : length, lengthSquared, Mat4, Vec3, Vec4;
import engine.core.table : Key, MaxLength, Table;
import engine.game.auras : hasAura;
import engine.game.defs : AuraKind;
import engine.game.events;
import engine.game.space : canSee;
import engine.game.unit : Unit, UnitId;
import engine.game.world : World;
import engine.scene.frame : Frame;
import std.algorithm : canFind, clamp, max, min, sort;
import std.math : cos, sin;
import std.sumtype : match;

/// Its number is what the server says of whoever has earned it.
@Table("shadows") struct ShadowDef
{
    @Key uint id;
    @MaxLength(80) string mesh;
    float eyes = 0;                 /// of the mesh, above its feet
    Motion stance;
    Vec3 colour;                    /// from 0 to 1
    float thick = 0;                /// from 0 to 1: how little one sees through it
    float above = 0;                /// yards: so much higher than whoever it stands behind
    float behind = 0;               /// yards
    uint stillMs;                   /// so long one has to stand
    uint risesMs, goesMs;
}

/// A row with its body, which the app has loaded.
struct ShadowBody
{
    ShadowDef row;
    const(Fighter)* fighter;
}

private float facingOf(const Presentation shown, UnitId id) { return shown.showings[id.value - 1].facing; }

/// Above its feet.
private float eyesOf(const Presentation shown, UnitId id)
{
    const fighter = shown.sides[id.value - 1].fighter;
    return fighter.eyes * fighter.size;
}

struct Shadows
{
    enum size_t most = 6;
    private enum float slowest = 0.5f;      /// yards a second that still count as standing: others are shown between two reports

    private struct One
    {
        uint number;                /// of the row, or 0
        Vec3 stood;
        float still = 0;            /// seconds
        float share = 0;            /// how far it has risen
    }

    const(ShadowBody)[] bodies;
    const(uint)[] earned;           /// by the place of each unit: the number of a row, or 0
    bool off;                       /// the player wants to see none
    private One[] all;
    private float clock = 0;

    void clear()
    {
        all = null;
        earned = null;
    }

    void arrange(const Moves moves)
    {
        auto old = all;
        all = null;
        foreach (before; moves.before)
            all ~= before && before.value <= old.length ? old[before.value - 1] : One.init;
    }

    void heard(const ref GameEvent event)
    {
        void ends(UnitId who)
        {
            if (who && who.value <= all.length)
                all[who.value - 1].still = 0;
        }
        event.match!(
            (const Damaged blow) { ends(blow.source); ends(blow.target); },
            (const CastLaunched done) { ends(done.caster); },
            (const _) {},
        );
    }

    void advance(const World world, UnitId own, const Presentation shown, float seconds)
    {
        clock += seconds;
        all.length = world.units.length;
        size_t[] wanted;
        const middle = shown.feet(own);
        foreach (i, ref one; all)
        {
            const unit = &world.units[i], feet = shown.feet(unit.id);
            if (length(feet - one.stood) > slowest * seconds || !rests(world, *unit))
                one.still = 0;
            else
                one.still += seconds;
            one.stood = feet;
            if (i < earned.length && earned[i] && find(earned[i]))
                one.number = earned[i];
            else
                one.still = 0;
            if (one.number && !off && !world.mode && one.still * 1000 >= find(one.number).row.stillMs && canSee(world, world.unit(own), *unit))
                wanted ~= i;
        }
        wanted.sort!((a, b) => lengthSquared(all[a].stood - middle) < lengthSquared(all[b].stood - middle));
        foreach (i, ref one; all)
        {
            const row = one.number ? &find(one.number).row : null;
            if (!row)
                continue;
            const rises = wanted[0 .. min($, most)].canFind(i);
            one.share = clamp(one.share + (rises ? seconds / row.risesMs : -seconds / row.goesMs) * 1000, 0.0f, 1.0f);
        }
    }

    private static bool rests(const World world, const ref Unit unit)
    {
        return unit.alive && !unit.cast_.spell && !unit.attacking && !hasAura(world, unit, AuraKind.stealth);
    }

    private const(ShadowBody)* find(uint number) const
    {
        foreach (i, ref one; bodies)
            if (one.row.id == number)
                return &bodies[i];
        return null;
    }

    /// How far that of somebody has risen, from 0 to 1.
    float shareOf(UnitId id) const { return id.value <= all.length ? all[id.value - 1].share : 0; }

    /// Between one's own body and the camera it is thinner, so that one sees where one goes.
    void show(ref Frame frame, const World world, UnitId own, const Presentation shown) const
    {
        enum float hides = 0.65f;
        foreach (i, ref one; all)
        {
            if (one.share <= 0)
                continue;
            const found = find(one.number), unit = world.units[i].id;
            const row = &found.row, fighter = found.fighter;
            const facing = shown.facingOf(unit), size = (shown.eyesOf(unit) + row.above) / row.eyes;
            const between = unit == own ? hides * max(0.0f, cos(facing - frame.camera.yaw)) : 0;
            const up = one.share * one.share * (3 - 2 * one.share);
            const feet = one.stood - Vec3(cos(facing), sin(facing), 0) * row.behind - Vec3(0, 0, (1 - up) * 0.45f * size * row.eyes);
            const clip = &fighter.motions.entries[row.stance].variations[0];
            BodyPose pose;
            sample(*clip, (clock + i * 0.7f) * 700 % clip.length, pose);     // slower than any living body breathes
            Mat4[] matrices;
            toMatrices(fighter.bones, pose, 0, 0, matrices);
            auto parts = fighter.instances(feet, facing, matrices, false, size);
            foreach (ref part; parts)
            {
                part.shade = Vec4(row.colour.x, row.colour.y, row.colour.z, row.thick * up * (1 - between));
                part.person = true;
            }
            frame.instances ~= parts;
        }
    }
}
