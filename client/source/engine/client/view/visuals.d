/// A spell selects a kit for each moment. A kit may have many shapes and may time a strike.
module engine.client.view.visuals;

import engine.client.view.animator : Showing;
import engine.client.view.attachments : Points;
import engine.client.view.impact : Shake;
import engine.client.view.moves : Moves;
import engine.client.view.stage : Stage, Strike;
import engine.client.view.missile : flightSeconds, Missile, retireOverdue;
import engine.client.view.states : States;
import engine.client.view.sweep : sample;
import engine.core.math : Vec3;
import engine.core.table : Key, Numbered, Optional, Ref, Table;
import engine.core.time : toMs;
import engine.game.defs : SpellDef, SpellId;
import engine.game.events;
import engine.game.unit : UnitId;
import engine.game.world : World;
import std.algorithm : min, remove, canFind;

@Table("spell_visuals") struct SpellVisualDef
{
    @Key @Numbered uint id;
    @Ref!SpellDef SpellId spell;
    @Optional @Ref!VisualKitDef uint aim, launch, impact, flight, state, tick, stateEnd, broken, interrupt;
}

@Table("visual_kits") struct VisualKitDef
{
    @Key uint id;
    uint swingMs, holdMs;
    bool atSwing;
    uint freezeMs, shakeMs;
    float shakeYards = 0, shakeHz = 0;
    float criticalSize = 1, criticalLight = 1;
}

enum Kind { glow, ray, flash, fragments, trail, sweep, crystal, spikes, tendrils, plates, whip }
enum Point { chest, mainArm, mainBlade, mainHand, feet }

@Table("kit_effects") struct KitEffectDef
{
    @Key @Numbered uint id;
    @Ref!VisualKitDef uint kit;
    Kind kind;
    Point point;
    Vec3 colour, edgeColour;    /// RGB bytes
    float startSize = 0, endSize = 0;
    uint durationMs, darkMs, count, riseMs, fallMs;
    float trailLength = 0, pulseLight = 1, pulseSize = 1;
    float clearance = 0, travel = 0, relief = 0;
    bool ragged;
    float speed = 0, spread = 0, length = 0, width = 0;
}

struct VisualTables
{
    const(SpellVisualDef)[] spells;
    const(VisualKitDef)[] kits;
    const(KitEffectDef)[] effects;

    SpellVisualDef find(SpellId spell) const
    {
        foreach (ref row; spells)
            if (row.spell == spell)
                return row;
        return SpellVisualDef.init;
    }

    VisualKitDef kit(uint id) const
    {
        foreach (ref row; kits)
            if (row.id == id)
                return row;
        return VisualKitDef.init;
    }
}

struct Visual
{
    const(KitEffectDef)* row;
    UnitId owner, other; // the moment chooses which of the two bodies carries the kit
    float age = 0, size = 1, light = 1;
    bool fresh = true;
    Vec3 origin, direction;
    bool placed;
    Vec3[] path, hands;
    uint strike;
    float radius = 0;
    const(KitEffectDef)* palette;
}

struct Aim
{
    SpellId spell;
    uint kit;
    float progress = 0;
    uint left;
    bool struck;
}

final class Visuals
{
    private VisualTables tables;
    private Stage stage;
    private UnitId own;
    private SpellLanded[] waiting;
    private float prediction = 0;
    private SpellId predicted;
    Shake shake;
    Aim[] aims;
    Points[] points;
    Visual[] active;
    Missile[] missiles;
    States states;

    this(VisualTables tables, Stage stage, UnitId own, size_t count)
    {
        this.tables = tables;
        this.stage = stage;
        states.tables = tables;
        this.own = own;
        aims.length = points.length = count;
    }

    void arrange(UnitId own, const Moves moves)
    {
        this.own = own;
        aims = moves.arranged(aims);
        points = moves.arranged(points);
        states.arrange(moves);
        missiles = missiles.remove!((ref Missile m) => !m.arrange(moves));
        foreach (i; 0 .. aims.length)
        {
            const id = UnitId(cast(uint)i + 1);
            foreach (ref s; stage.abilities(id))
            {
                if (s.hit.target)
                {
                    s.hit.caster = id;
                    s.hit.target = moves.now(s.hit.target);
                }
                s.target = moves.now(s.target);
            }
            stage.abilities(id) = stage.abilities(id).remove!(s => s.confirmed && !s.target);
        }
        foreach (ref v; active)
        {
            v.owner = moves.now(v.owner);
            v.other = moves.now(v.other);
        }
        active = active.remove!(v => !v.owner || !v.other);
        foreach (ref hit; waiting)
        {
            hit.caster = moves.now(hit.caster);
            hit.target = moves.now(hit.target);
        }
        waiting = waiting.remove!(hit => !hit.caster || !hit.target);
    }

    void predict(SpellId spell, float progress)
    {
        predicted = spell;
        prediction = progress;
    }

    private void start(uint id, UnitId owner, UnitId other, bool critical = false, uint strike = 0)
    {
        if (!id || !owner || !other)
            return;
        const kit = tables.kit(id);
        foreach (ref effect; tables.effects)
            if (effect.kit == id)
            {
                auto v = Visual(&effect, owner, other, 0,
                    critical ? kit.criticalSize : 1, critical ? kit.criticalLight : 1);
                v.strike = strike;
                if (effect.kind == Kind.sweep)
                    sample(v, points[owner.value - 1]);
                active ~= v;
            }
    }

    void press(UnitId id, SpellId spell, uint request)
    {
        const row = tables.find(spell);
        if (row.flight || tables.kit(row.launch).atSwing)
            stage.abilities(id) ~= Strike(spell, stage.instant(id, spell, request), request);
        else
            stage.predictInstant(id, spell, request);
    }

    void refused(UnitId id, uint request)
    {
        stage.refused(id, request);
        auto list = stage.abilities(id);
        foreach (s; list)
            if (s.request == request && !s.confirmed)
                active = active.remove!(v => v.owner == id && v.strike && v.strike == s.number);
        stage.abilities(id) = list.remove!(s => s.request == request && !s.confirmed);
    }

    void tick(const Damaged hit)
    {
        if (!hit.periodic || !hit.outcome.landed)
            return;
        const row = tables.find(hit.spell);
        start(row.tick, hit.target, hit.source ? hit.source : hit.target, hit.outcome == Outcome.critical);
        states.pulse(hit);
    }

    void begin(const CastStarted cast_)
    {
        states.begin(cast_.caster);
        const row = tables.find(cast_.spell);
        if (row.aim)
            aims[cast_.caster.value - 1] = Aim(cast_.spell, row.aim, 0, cast_.castMs ? cast_.castMs : uint.max);
    }

    void stop(UnitId who)
    {
        auto aim = &aims[who.value - 1];
        if (aim.struck)
        {
            stage.animation(who).stopAction();
            active = active.remove!(v => v.owner == who && v.row.kind == Kind.trail);
        }
        *aim = Aim.init;
    }

    /// The launch of a timed strike releases its existing action. Do not start it again.
    bool launch(const CastLaunched done, bool predictedAction = false, const World world = null)
    {
        const row = tables.find(done.spell);
        if (!row.id)
            return false;
        const kit = tables.kit(row.launch);
        auto aim = &aims[done.caster.value - 1];
        const started = aim.struck;
        *aim = Aim.init;
        if (kit.atSwing || row.flight)
        {
            const limit = Stage.longest + (row.flight ? flightSeconds(world, done) : 0);
            auto list = stage.abilities(done.caster);
            if (row.flight)
                retireOverdue(list, done);
            if (predictedAction)
                foreach (ref s; list)
                    if (!s.confirmed && s.spell == done.spell)
                    {
                        s.confirmed = true;
                        if (row.flight)
                            s.remaining = limit;
                        s.target = done.target;
                        return true;
                    }
            const n = predictedAction ? 0 : stage.instant(done.caster, done.spell, 0);
            Strike s = {spell: done.spell, number: n, confirmed: true, target: done.target, remaining: limit};
            stage.abilities(done.caster) ~= s;
            return true;
        }
        if (!kit.swingMs)
        {
            if (row.interrupt && !done.target)
                return false;
            if (row.interrupt)
                states.interrupts ~= done;
            const before = active.length;
            start(row.launch, done.caster, done.target ? done.target : done.caster);
            foreach (ref v; active[before .. $])
                if (v.row.kind == Kind.spikes)
                    foreach (ref effect; world.rules.effectsOf(done.spell))
                        if (effect.targets.radius)
                            v.radius = effect.targets.radius;
            return false;
        }
        if (!started)
        {
            stage.timed(done.caster, done.spell, kit.swingMs, kit.holdMs);
            start(kit.id, done.caster, done.target);
        }
        stage.animation(done.caster).releaseHit();
        return true;
    }

    /// Only contact feedback can wait for an early confirmation.
    bool defer(const SpellLanded hit)
    {
        const row = tables.find(hit.spell);
        if (!row.id || !hit.caster)
            return false;
        if (tables.kit(row.launch).atSwing || row.flight)
        {
            foreach (ref s; stage.abilities(hit.caster))
                if (s.confirmed && s.remaining > 0 && s.spell == hit.spell && s.target == hit.target && !s.hit.target)
                {
                    s.hit = hit;
                    if (hit.outcome == Outcome.critical)
                        foreach (ref v; active)
                            if (v.owner == hit.caster && v.strike && v.strike == s.number)
                            {
                                const kit = tables.kit(v.row.kit);
                                v.size = kit.criticalSize;
                                v.light = kit.criticalLight;
                            }
                    if (row.flight || !hit.outcome.landed)
                        break;
                    return true;
                }
        }
        if (row.state && hit.outcome.landed)
            states.landed ~= hit;
        if (tables.kit(row.launch).swingMs && stage.animation(hit.caster).timed)
        {
            waiting ~= hit;
            return true;
        }
        contact(hit);
        return false;
    }

    private void contact(const SpellLanded hit)
    {
        if (!hit.outcome.landed)
            return;
        const row = tables.find(hit.spell);
        const kit = tables.kit(row.impact);
        start(row.impact, hit.target, hit.caster, hit.outcome == Outcome.critical);
        if (kit.freezeMs)
        {
            stage.animation(hit.caster).freeze(kit.freezeMs);
            stage.animation(hit.target).freeze(kit.freezeMs);
        }
        if (own == hit.caster || own == hit.target)
            shake.start(kit.shakeMs, kit.shakeYards, kit.shakeHz);
    }

    void advance(const World world, const Showing[] units, float seconds)
    {
        import engine.game.cast_ : timesOf;
        shake.advance(seconds);
        states.advance(world, seconds);
        active ~= states.ends;
        states.ends = null;
        foreach (i; 0 .. aims.length)
        {
            const id = UnitId(cast(uint)i + 1);
            const playing = stage.animation(id).strikes[0];
            foreach (ref s; stage.abilities(id))
            {
                s.playing = s.number && s.number == playing;
                s.remaining -= seconds;
            }
        }
        size_t kept;
        foreach (ref v; active)
        {
            if (!v.fresh)
                v.age += seconds * 1000;
            const lifetime = v.row.kind == Kind.spikes ?
                v.row.riseMs + v.row.durationMs + v.row.fallMs : v.row.durationMs;
            if (v.age < lifetime)
                active[kept++] = v;
        }
        active.length = kept;
        foreach (i, ref aim; aims)
        {
            if (!aim.spell)
                continue;
            const unit = &world.units[i];
            if (!units[i].alive || units[i].stunned || world.ended)
            {
                stop(unit.id);
                continue;
            }
            const cast_ = unit.cast_;
            if (cast_.spell == aim.spell)
            {
                aim.left = toMs(cast_.ends - world.now);
                const total = toMs(cast_.length);
                aim.progress = total ? 1 - min(1, float(aim.left) / total) : 1;
            }
            else if (unit.id == own && predicted == aim.spell)
            {
                const total = timesOf(world, *unit, world.rules.spell(aim.spell)).castMs;
                aim.left = cast(uint)(total * (1 - prediction));
            }
            if (unit.id == own && predicted == aim.spell)
                aim.progress = prediction;
            const kit = tables.kit(tables.find(aim.spell).launch);
            if (kit.swingMs && !aim.struck && aim.left <= kit.swingMs)
            {
                aim.struck = true;
                stage.timed(unit.id, aim.spell, kit.swingMs, kit.holdMs);
                start(kit.id, unit.id, cast_.target ? cast_.target : unit.id);
            }
        }
    }

    SpellLanded[] released(const World scene = null, float step = 0)
    {
        SpellLanded[] now;
        foreach (i; 0 .. aims.length)
            markers(UnitId(cast(uint)i + 1), now, scene);
        missiles = missiles.remove!((ref Missile m) => !m.advance(scene, points, step));
        size_t kept;
        foreach (hit; waiting)
            if (stage.animation(hit.caster).timed)
                waiting[kept++] = hit;
            else
            {
                contact(hit);
                now ~= hit;
            }
        waiting.length = kept;
        foreach (i, ref aim; aims)
            if (aim.struck && !stage.animation(UnitId(cast(uint) i + 1)).timed)
                aim.kit = 0;    // The hold expired. Remember the swing, even after the glow has gone.
        foreach (ref v; active)
            v.fresh = false;    // All starts get one full frame, including hits released by the marker.
        return now;
    }

    /// reached belongs to the clip that ran at the start of advance, even if the queue moved on.
    private void markers(UnitId id, ref SpellLanded[] now, const World scene)
    {
        auto anim = &stage.animation(id);
        auto list = stage.abilities(id);
        size_t kept;
        foreach (ref s; list)
        {
            const row = tables.find(s.spell);
            if (s.remaining <= 0 && !s.hit.target)
            {
                missiles = missiles.remove!(m => m.follows(id, s));
                continue;
            }
            if (s.playing)
                foreach (m; anim.reached)
                {
                    if (m.name == "swing" && !s.past && !row.flight)
                        start(row.launch, id, id, s.hit.outcome == Outcome.critical, s.number);
                    if (m.name == "hit")
                        s.past = true;
                    if (m.name == "releaseLeft" || m.name == "releaseRight" || m.name == "releaseChest")
                        s.release = m.name;
                }
            const numbers = anim.strikes;
            const gone = !s.number || !numbers[].canFind(s.number);
            if (row.flight)
            {
                if (s.confirmed && !flight(id, s, row.flight, gone, scene))
                    continue;
            }
            else
            {
                s.past |= gone;
                if (s.hit.target && s.past)
                {
                    if (s.hit.outcome.landed)
                    {
                        contact(s.hit);
                        now ~= s.hit;
                    }
                    continue;
                }
            }
            list[kept++] = s;
        }
        stage.abilities(id) = list[0 .. kept];
    }

    private bool flight(UnitId id, ref Strike s, uint kit, bool gone, const World scene)
    {
        if (!s.target || scene.ended || !scene.unit(s.target).alive)
            return false;
        if (!s.past)
        {
            foreach (ref effect; tables.effects)
                if (effect.kit == kit)
                    missiles ~= Missile(id, s.target, s.spell, &effect, s.number);
            s.past = true;
        }
        foreach (ref m; missiles)
            if (m.follows(id, s) && !m.missed)
            {
                if (s.release.length || gone)
                    m.release = s.release.length ? s.release : "releaseRight";
                if (s.hit.target)
                {
                    m.missed = !s.hit.outcome.landed;
                    if (!m.missed)
                        m.target = UnitId.init;
                }
            }
        return !s.hit.target;
    }

    const(KitEffectDef)[] effects() const { return tables.effects; }
}
