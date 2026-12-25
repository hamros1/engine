/// Persistent kits come from the current aura list, including a full picture on entry.
module engine.client.view.states;

import engine.client.view.attachments : Points;
import engine.client.view.moves : Moves;
import engine.client.view.realms : Realms;
import engine.core.math : length, Vec3;
import engine.client.view.kits : isCapture;
import engine.client.view.visuals : Kind, KitEffectDef, Visual, VisualTables;
import engine.core.time : toMs;
import engine.game.defs : SpellId;
import engine.game.events;
import engine.game.tether : tetherOf;
import engine.game.unit : UnitId;
import engine.game.powers : stageOf;
import engine.game.world : World;
import std.algorithm : any, max, min, remove;
import std.math : PI, sin;

struct State
{
    UnitId target, caster;
    SpellId spell;
    uint slot, place;
    const(KitEffectDef)* row;
    float age = 0, pulse = 0, fade = 1, size = 1, light = 1;
    float snapsAt = 0;          /// of a tether, yards from its caster
    uint fall;
    bool seen, lit;
    Vec3 last;                  /// where it left its last afterimage
    Vec3 tint;                  /// of a current: the colour of the class that it is on

    /// Around 1, for what beats.
    float beat() const
    {
        return row.speed ? 1 + 0.18f * sin(2 * float(PI) * row.speed * age / 1000) : 1;
    }

    float growth() const
    {
        return row.riseMs ? min(1, age / row.riseMs) : 1;
    }
}

struct States
{
    VisualTables tables;
    State[] items;
    Realms realms;
    SpellLanded[] landed;
    Visual[] ends;
    CastLaunched[] interrupts;
    private float[] hovers;     /// yards, of every body

    /// Are the forearms of this body drawn as something else?
    bool changesArms(UnitId id) const
    {
        import engine.client.view.visuals : isLimb;
        foreach (ref s; items)
            if (s.target == id && s.row.kind.isLimb)
                return true;
        return false;
    }

    /// Does this body stay as it was when something began?
    bool holdsStill(UnitId id) const
    {
        foreach (ref s; items)
            if (s.target == id && s.seen && tables.kit(s.row.kit).still)
                return true;
        return false;
    }

    float hover(UnitId id) const @safe
    {
        return id.value <= hovers.length ? hovers[id.value - 1] : 0;
    }

    /// Whoever moves fast enough leaves a picture of itself every few steps.
    void leaveBehind(const Points[] points)
    {
        foreach (ref s; items)
            if (s.row.kind == Kind.afterimage)
            {
                const at = points[s.target.value - 1].feet;
                if (length(at - s.last) < s.row.length)
                    continue;
                if (s.last != Vec3.init)
                    ends ~= Visual(s.row, s.target, s.target);
                s.last = at;
            }
    }

    void begin(UnitId target)
    {
        interrupts = interrupts.remove!(launch => launch.target == target);
    }

    /// The launch identifies the interrupting kit. A confirmed stop supplies the interrupted palette.
    void stopped(const CastStopped stop)
    {
        const aim = tables.find(stop.spell).aim;
        if (aim && stop.by && stop.by != stop.caster)
            foreach (ref launch; interrupts)
                if (launch.caster == stop.by && launch.target == stop.caster)
                {
                    const kit = tables.find(launch.spell).interrupt;
                    foreach (ref charge; tables.effects)
                        if (charge.kit == aim)
                        {
                            foreach (ref row; tables.effects)
                                if (row.kit == kit)
                                {
                                    Visual v = {row: &row, owner: stop.caster, other: stop.by, palette: &charge};
                                    ends ~= v;
                                }
                            break;
                        }
                    break;
                }
        begin(stop.caster);
    }

    void arrange(const Moves moves)
    {
        hovers = null;
        realms.arrange(moves);
        foreach (ref s; items)
        {
            s.target = moves.now(s.target);
            s.caster = moves.now(s.caster);
        }
        items = items.remove!(s => !s.target);
        foreach (ref launch; interrupts)
        {
            launch.caster = moves.now(launch.caster);
            launch.target = moves.now(launch.target);
        }
        interrupts = interrupts.remove!(l => !l.target || !l.caster);
        foreach (ref v; ends)
        {
            v.owner = moves.now(v.owner);
            v.other = moves.now(v.other);
        }
        ends = ends.remove!(v => !v.owner || !v.other);
    }

    void pulse(const Damaged hit)
    {
        const tick = tables.find(hit.spell).tick;
        if (!tick)
            return;
        foreach (ref s; items)
            if (s.target == hit.target && s.spell == hit.spell && s.caster == hit.source && !s.fall)
                foreach (ref effect; tables.effects)
                    if (effect.kit == tick)
                    {
                        s.pulse = effect.durationMs;
                        s.lit = true;
                    }
    }

    void removed(const AuraRemoved end)
    {
        // What has closed round somebody opens again, whatever ended it.
        enum opens = 420;           // ours, ms
        foreach (ref s; items)
            if (s.row.kind.isCapture && s.spell == end.spell && s.target == end.target && s.caster == end.caster)
                s.fall = opens;
        if (end.reason != AuraEnd.expired && end.reason != AuraEnd.broken)
            return;
        const row = tables.find(end.spell);
        const kit = end.reason == AuraEnd.broken ? row.broken : row.stateEnd;
        if (!kit)
            return;
        foreach (ref effect; tables.effects)
            if (effect.kit == kit)
            {
                if (effect.kind == Kind.fragments)
                    ends ~= Visual(&effect, end.target, end.caster ? end.caster : end.target);
                else
                    foreach (ref s; items)
                        if (s.spell == end.spell && s.target == end.target && s.caster == end.caster)
                            s.fall = effect.fallMs;
            }
    }

    void advance(const World world, float seconds)
    {
        const ms = seconds * 1000;
        ends = ends.remove!(v => world.ended || !world.unit(v.owner).alive);
        // The launch and stop arrive in order. Discard attempts against an idle target.
        interrupts = interrupts.remove!(l => world.ended || !world.unit(l.target).cast_.spell);
        foreach (ref s; items)
        {
            s.seen = false;
            s.age += ms;
            if (!s.lit)
                s.pulse = max(0, s.pulse - ms);
            s.lit = false;
            if (s.fall)
                s.fade -= ms / s.fall;
        }
        foreach (ref unit; world.units)
        {
            if (world.ended || !unit.alive)
                continue;
            const second = world.rules.secondary(unit.class_);
            foreach (ref look; tables.classes)
                if (look.class_ == unit.class_)
                {
                    grow(look.powerKit, unit.id, unit.powers[world.rules.class_(unit.class_).power].whole);
                    if (second)
                    {
                        const points = unit.powers[second.power].whole;
                        grow(look.secondaryKit, unit.id, world.rules.powers[second.power].pointMs ? points : stageOf(points, world.maximumOf(unit, second.power)));
                    }
                }
            foreach (ref aura; unit.auras)
            {
                const row = tables.find(aura.spell), state = row.state;
                if (state && !(row.without && unit.auras.any!((ref const other) => other.spell == row.without)))
                    show(state, unit.id, aura.caster, aura.spell, aura.id, aura.stacks,
                        toMs(aura.length - (aura.ends - world.now)), tables.tint(unit.class_));
                if (auto tie = tetherOf(world, aura.spell))
                    foreach (ref s; items)
                        if (s.target == unit.id && s.slot == aura.id)
                            s.snapsAt = tie.snapsAt;
            }
        }
        hovers.length = world.units.length;
        foreach (i, ref height; hovers)
        {
            float wanted = 0, climbs = height < -1 ? 14 : 2.5f;     // ours, yards a second
            foreach (ref s; items)
                if (s.target == world.units[i].id && s.seen)
                {
                    const kit = tables.kit(s.row.kit);
                    wanted = kit.hoverYards < 0 ? kit.hoverYards : max(wanted, kit.hoverYards);
                    climbs = max(climbs, kit.hoverSpeed);
                }
            height = wanted > height ? min(wanted, height + climbs * seconds) : max(wanted, height - climbs * seconds);
        }
        landed = null;
        items = items.remove!(s => world.ended || !world.unit(s.target).alive ||
            !s.seen && (!s.fall || s.fade <= 0));
        foreach (ref s; items)
            if (s.row.kind == Kind.realm && s.seen)
                realms.hold(s.target, s.row, world.unit(s.target).body_.position, s.age);
        realms.advance(seconds);
        foreach (i, ref s; items)
        {
            s.place = 0;
            foreach (ref other; items[0 .. i])
                if (other.target == s.target && other.row == s.row)
                    ++s.place;
        }
    }

    private void grow(uint kit, UnitId unit, int level)
    {
        if (kit && level)
            show(kit, unit, unit, SpellId.init, 0, level, 0);
    }

    private void show(uint state, UnitId target, UnitId caster, SpellId spell, uint slot, int level, float age, Vec3 tint = Vec3(1, 1, 1))
    {
        foreach (ref row; tables.effects)
        {
            if (row.kit != state || level < row.minStacks)
                continue;
            // A higher threshold replaces the smaller glow on the same hand.
            if (row.minStacks && tables.effects.any!(next => next.kit == state
                && next.kind == row.kind && next.point == row.point
                && next.minStacks > row.minStacks && next.minStacks <= level))
                continue;
            State* found;
            foreach (ref s; items)
                if (!s.seen && s.target == target && s.row == &row &&
                    (s.caster && caster ? s.caster == caster : s.slot == slot))
                {
                    found = &s;
                    break;
                }
            if (!found)
            {
                State s = {target: target, spell: spell, row: &row, tint: tint};
                // A player entering sight may already be near the end of the aura.
                s.age = age;
                items ~= s;
                found = &items[$ - 1];
            }
            found.seen = true;
            found.caster = caster;
            found.slot = slot;
            found.fall = 0;
            found.fade = 1;
            foreach (hit; landed)
                if (hit.target == target && hit.caster == caster && hit.spell == spell)
                {
                    const kit = tables.kit(state);
                    found.size = hit.outcome == Outcome.critical ? kit.criticalSize : 1;
                    found.light = hit.outcome == Outcome.critical ? kit.criticalLight : 1;
                }
        }
    }
}
