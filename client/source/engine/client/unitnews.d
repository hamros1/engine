/// What the server says about each unit: who is there, how they are, and what is on them. Handlers of ClientState, which mixes them in.
module engine.client.unitnews;

import engine.client.predict.moving : Prediction = Mover;
import engine.client.predict.snapshots : medium, vector;
import engine.client.seen : SeenAura, SeenUnit;
import engine.client.view.track : Pose;
import engine.core.bytes : WireException;
import engine.core.time : fromMs;
import engine.game.control : OwnState;
import engine.game.movement : MoveLimits;
import engine.game.unit : Body;
import engine.protocol;

package mixin template UnitNews()
{
    @Handles(State.inArea) void on(in SpawnUnit m)
    {
        const known = m.unit in world.units;
        if (!m.unit || known && m.unit == world.area.you)
            throw new WireException("invalid spawn");
        const at = heard(m.tick);
        SeenUnit unit = SeenUnit(m.kind, m.definition, m.owner, world.sideOf(m.unit, m.side), m.level, m.name, m.maxHealth, m.powerKind, m.maxPower);
        unit.vitals = Vitals(m.tick, m.unit, m.health, m.power, 0, m.secondary);
        unit.flags = m.flags;
        unit.looks = m.looks.dup;
        unit.colours = m.colours.dup;
        foreach (aura; m.auras)
            unit.auras[aura.slot] = SeenAura(aura, at);
        unit.appeared = at;
        unit.since = known ? known.since : at;
        unit.pose = Pose(isWatched(m.unit) ? world.besideLatest : at, vector(m.position), cast(float) decodeFacing(m.facing), medium(m.flags),
            m.flags.has(MoverFlag.travelling), m.flags.has(MoverFlag.forced), m.flags.has(MoverFlag.airJumped));
        if (m.unit != world.area.you)
            unit.track.heard(unit.pose);
        else if (!world.area.tick)
        {
            // Only a new match starts at rest. Re-entry needs velocity and limits from the snapshot.
            Body body_ = {position: unit.pose.position, facing: unit.pose.facing, medium: unit.pose.medium};
            world.reported = OwnState(at, 0, body_, MoveLimits(m.flags.has(MoverFlag.held)),
                m.flags.has(MoverFlag.mayTurn), m.flags.has(MoverFlag.alive));
            world.own = new Prediction(map, movement, world.reported);
        }
        world.units[m.unit] = unit;
    }

    @Handles(State.inArea) void on(in Renamed m)
    {
        heard(m.tick);
        known(m.unit).name = m.name.idup;
    }

    @Handles(State.inArea) void on(in RemoveUnit m)
    {
        heard(m.tick);
        world.units.remove(m.unit);
        foreach (ref unit; world.units)
        {
            if (unit.casting.target == m.unit)
                unit.casting.target = 0;
            foreach (ref aura; unit.auras)
                if (aura.data.caster == m.unit)
                    aura.data.caster = 0;
        }
        // Another one can take the number before this step is shown. What was heard is not about them.
        void forget(ref ushort number)
        {
            if (number == m.unit)
                number = 0;
        }
        foreach (ref hit; world.hits)
        {
            forget(hit.source);
            forget(hit.target);
        }
        foreach (ref end; world.ended)
        {
            forget(end.caster);
            forget(end.target);
            forget(end.by);
        }
        foreach (ref change; world.removed)
        {
            forget(change.unit);
            forget(change.caster);
        }
        foreach (ref gone; world.zonesGone)
            forget(gone.by);
        if (m.unit == world.area.you)
            world.own = null;
    }

    @Handles(State.inArea) void on(in Vitals m)
    {
        heard(m.tick);
        auto unit = &known(m.unit);
        unit.vitals = m;
        if (!m.health)
        {
            unit.flags.remove(MoverFlag.alive);
            unit.flags.remove(MoverFlag.mayTurn);
            if (m.unit == world.area.you)
            {
                // A match result can restore this pose before the last snapshot arrives.
                world.reported.alive = world.reported.mayTurn = false;
                if (world.own)
                    world.own.died();
                world.casts.finish();
            }
            else
                unit.track.stop();
        }
    }

    @Handles(State.inArea) void on(in AuraChanged m)
    {
        const at = heard(m.tick);
        auto unit = &known(m.unit);
        if (m.change == AuraChange.applied)
            unit.auras[m.slot] = SeenAura(AuraState(m.slot, m.spell, m.caster, m.stacks, m.remainingMs, m.durationMs, m.tickDamage, m.slow), at);
        else
        {
            world.removed ~= m;
            unit.auras.remove(m.slot);
        }
    }

    @Handles(State.inArea) void on(in ControlState m)
    {
        heard(m.tick);
        if (auto unit = m.unit in world.units)
            unit.controls = ControlState(m.tick, m.unit, m.groups.dup, m.lockedBy, m.lockedSchools, m.lockedMs);
    }

    @Handles(State.inArea) void on(in Talents m)
    {
        heard(m.tick);
        if (auto unit = m.unit in world.units)
        {
            unit.talents = m.active.dup;
            unit.planned = m.planned.dup;
            unit.later = m.later.dup;
        }
    }

    @Handles(State.inArea) void on(in OpenCooldowns m)
    {
        const at = heard(m.tick);
        if (auto unit = m.unit in world.units)
            foreach (entry; m.list)
                unit.cooldowns[entry.spell] = at + fromMs(entry.ms);
    }

    @Handles(State.inArea) void on(in UnitLooks m)
    {
        const at = heard(m.tick);
        auto unit = &known(m.unit);
        unit.looks = m.looks.dup;
        unit.colours = m.colours.dup;
        if (m.rising)
        {
            unit.rising = m.rising;
            unit.risen = at;
        }
    }

    @Handles(State.inArea) void on(in Attention m)
    {
        heard(m.tick);
        known(m.unit).after = m.target;
    }
}
