/// A spell selects a kit for each moment. A kit may have many shapes and may time a strike.
module engine.client.view.visuals;

public import engine.client.view.active : Aim, aimAhead, Visual;
public import engine.client.view.kits;
import engine.client.view.animator : Animator, Showing;
import engine.client.view.attachments : Points;
import engine.client.view.crowd : CrowdDef, crowdOf;
import engine.client.view.effects : Layers;
import engine.client.view.impact : Drama, Shake;
import engine.client.view.leap : Leap, refuse;
import engine.client.view.moves : Moves;
import engine.client.view.stage : Stage, Strike;
import engine.client.view.missile : arranged, echoesOf, flightSeconds, Missile, retireOverdue, swarmOf;
import engine.client.view.states : States;
import engine.client.view.sweep : sample;
import engine.core.math : Vec3;
import engine.core.time : toMs;
import engine.game.defs : SpellDef, SpellId;
import engine.game.events;
import engine.game.travel : pathLength, wayOf;
import engine.game.unit : UnitId;
import engine.game.world : World;
import std.algorithm : max, min, remove, canFind;

final class Visuals
{
    package VisualTables tables;
    package Stage stage;
    package UnitId own;
    package const World world;
    private SpellLanded[] waiting;
    private float prediction = 0;
    private SpellId predicted;
    float clock = 0;    /// seconds, for what never stands still
    Shake shake;
    Drama drama;
    Aim[] aims;
    Points[] points;
    Leap[] leaps;
    Visual[] active;
    Missile[] missiles;
    States states;
    package Layers layers;
    package const(CrowdDef)* crowd;     /// or null. Then the whole screen belongs to whom an effect concerns

    this(VisualTables tables, Stage stage, UnitId own, size_t count, const World world = null)
    {
        this.tables = states.tables = tables;
        this.stage = stage;
        this.world = world;
        this.own = own;
        aims.length = points.length = leaps.length = count;
        crowd = world ? crowdOf(tables.crowds, world) : null;
    }

    void arrange(UnitId own, const Moves moves)
    {
        this.own = own;
        aims = moves.arranged(aims);
        points = moves.arranged(points);
        leaps = moves.arranged(leaps);
        states.arrange(moves);
        missiles = missiles.remove!((ref Missile m) => !m.arrange(moves));
        foreach (i; 0 .. aims.length)
        {
            const id = UnitId(cast(uint)i + 1);
            stage.abilities(id) = arranged(stage.abilities(id), id, moves);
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

    package void start(uint id, UnitId owner, UnitId other, bool critical = false, uint strike = 0)
    {
        if (!id || !owner || !other)
            return;
        const kit = tables.kit(id);
        if (own == owner || own == other || kit.forAll && !crowd && !(world && world.unit(owner).apart))
        {
            shake.start(kit.shakeMs, kit.shakeYards, kit.shakeHz);
            drama.widen(kit.widen, kit.widenMs);
            if (!(crowd && states.realms.covers) && drama.blacken(critical ? max(kit.blackMs, kit.openBlackMs) : kit.blackMs) && critical)
                drama.split(points[other.value - 1].feet, points[owner.value - 1].feet, kit.openCutMs, kit.cutStyle);
        }
        foreach (effect; tables.of(id))
        {
            auto v = Visual(effect, owner, other, 0, critical ? kit.criticalSize : 1, critical ? kit.criticalLight : 1);
            v.strike = strike;
            if (effect.kind == Kind.sweep)
                sample(v, points[owner.value - 1]);
            active ~= v;
        }
    }

    /// Once, off whatever the foot finds in the air. What falls or reaches down gets as far as the floor.
    void airJump(UnitId id, uint kit, float floor)
    {
        const before = active.length;
        start(kit, id, id);
        foreach (ref v; active[before .. $])
            v.ground = floor;
    }

    /// Predicted at the press, or told by the launch.
    void leap(const World world, UnitId id, SpellId spell, UnitId target, Vec3 at, uint request = 0)
    {
        const height = tables.kit(tables.find(spell).launch).leapYards;
        auto effect = wayOf(world, world.unit(id), spell, target);
        if (!height || !effect || leaps[id.value - 1].height)
            return;
        // The answer to a prediction finds the launch already shown.
        if (request)
        {
            const before = active.length;
            start(tables.find(spell).launch, id, target ? target : id);
            aimAhead(active[before .. $], world, id, target, points[id.value - 1].chest);
        }
        leaps[id.value - 1] = Leap(height, spell, at, pathLength(world, world.unit(id), *effect, target), request);
    }

    /// Return true only if this request owns a prediction that can be undone.
    bool press(UnitId id, SpellId spell, uint request)
    {
        const row = tables.find(spell);
        const kit = tables.kit(row.launch);
        if (kit.swingMs)
        {
            auto aim = &aims[id.value - 1];
            if (aim.request)
                return false;
            stage.timed(id, spell, kit.swingMs, kit.holdMs, request);
            aim.request = request;
            aim.strike = stage.animation(id).strikes[0];
            start(kit.id, id, id, false, aim.strike);
        }
        else if (row.flight || kit.atSwing)
            stage.abilities(id) ~= Strike(spell, stage.instant(id, spell, request), request);
        else
            stage.predictInstant(id, spell, request);
        return true;
    }

    void refused(UnitId id, uint request)
    {
        stage.refused(id, request);
        refuse(leaps[id.value - 1], stage, id, request);
        auto aim = &aims[id.value - 1];
        if (request && aim.request == request)
        {
            active = active.remove!(v => v.owner == id && v.strike == aim.strike);
            *aim = Aim.init;
        }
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
        auto aim = &aims[cast_.caster.value - 1];
        if (const kit = tables.find(cast_.spell).aim)
            *aim = Aim(cast_.spell, kit, 0, cast_.castMs ? cast_.castMs : uint.max, laid: aim.spell == cast_.spell ? aim.laid : Aim.init.laid);     // foretold, and then said by the server
    }

    void stop(UnitId who)
    {
        auto aim = &aims[who.value - 1];
        if (aim.struck)
        {
            stage.animation(who).stopAction();
            active = active.remove!(v => v.owner == who && v.strike == aim.strike);
        }
        *aim = Aim.init;
    }

    /// The launch of a timed strike releases its existing action. Do not start it again.
    bool launch(const CastLaunched done, bool predictedAction = false, const World world = null, uint request = 0)
    {
        const row = tables.find(done.spell);
        if (!row.id)
            return false;
        const kit = tables.kit(row.launch);
        if (row.swarm && world)
            missiles ~= swarmOf(world, done, tables);
        if (world && world.zones.length)
            missiles ~= echoesOf(world, done, tables);
        auto aim = &aims[done.caster.value - 1];
        const matches = predictedAction && request && aim.request == request;
        const winding = !aim.request && aim.spell == done.spell;
        const started = matches || (winding && aim.struck);
        const strike = aim.strike;
        if (matches || winding)
            *aim = Aim.init;
        if (kit.atSwing || row.flight)
        {
            const limit = Stage.longest + (row.flight ? flightSeconds(world, done) : 0);
            auto list = stage.abilities(done.caster);
            if (row.flight)
                retireOverdue(list, done);
            if (predictedAction)
                foreach (ref s; list)
                    if (!s.confirmed && s.spell == done.spell && (!request || s.request == request))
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
            if (row.interrupt && !done.target || kit.leapYards && predictedAction)
                return false;
            if (row.interrupt) states.interrupts ~= done;
            const before = active.length;
            start(row.launch, done.caster, done.target ? done.target : done.caster);
            aimAhead(active[before .. $], world, done.caster, done.target, points[done.caster.value - 1].chest);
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
            start(kit.id, done.caster, done.target, false, stage.animation(done.caster).strikes[0]);
        }
        // The original hold may already have expired. Never release a replacement.
        if (!started || stage.animation(done.caster).strikes[0] == strike)
            stage.animation(done.caster).releaseHit();
        return true;
    }

    /// A proc. Its body goes on with what it does, so there is only light, and whatever flies.
    void triggered(const SpellTriggered proc, const World world)
    {
        const row = tables.find(proc.spell);
        missiles ~= swarmOf(world, CastLaunched(proc.caster, proc.spell, proc.target), tables);
        if (row.launch && !tables.kit(row.launch).swingMs)
            start(row.launch, proc.caster, proc.target ? proc.target : proc.caster);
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
    }

    void advance(const World world, const Showing[] units, float seconds)
    {
        import engine.game.cast_ : timesOf;
        clock += seconds;
        shake.advance(seconds);
        states.advance(world, seconds, crowd = crowdOf(tables.crowds, world), own, points[own.value - 1].feet);
        states.leaveBehind(points);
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
            if (v.row.kind == Kind.realm)
                states.realms.hold(v.owner, v.row, points[v.owner.value - 1].feet, v.age, v.other);
            const lifetime = v.row.kind == Kind.spikes ? v.row.riseMs + v.row.durationMs + v.row.fallMs : v.row.durationMs;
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
                aim.target = cast_.target;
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
            if (!aim.struck) stage.tense(unit.id, aim.spell, aim.progress, aim.left);
            if (unit.id == own && !aim.struck)
                drama.wanted = tables.kit(tables.find(aim.spell).aim).closer * aim.progress;
            const kit = tables.kit(tables.find(aim.spell).launch);
            if (kit.swingMs && !aim.struck && aim.left <= kit.swingMs)
            {
                aim.struck = true;
                stage.timed(unit.id, aim.spell, kit.swingMs, kit.holdMs);
                aim.strike = stage.animation(unit.id).strikes[0];
                start(kit.id, unit.id, cast_.target ? cast_.target : unit.id, false, aim.strike);
            }
        }
        drama.advance(seconds);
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
        foreach (ref v; active) v.fresh = false;    // All starts get one full frame, including hits released by the marker.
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
                    s.past |= m.name == "hit" && !row.flight;       // past means thrown there, and the answer may still be on its way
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
            foreach (effect; tables.of(kit))
                missiles ~= Missile(id, s.target, s.spell, effect, s.number);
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

    /// Read the clip and markers driving the current frame without advancing them.
    ref const(Animator) animation(UnitId id) { return stage.animation(id); }

    const(KitEffectDef*)[] of(uint kit) const { return tables.of(kit); }
}
