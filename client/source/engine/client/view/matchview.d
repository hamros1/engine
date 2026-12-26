/// The visible units in the form used by targeting, HUD and the shared cast checks.
/// Never stepped. Only ClientState advances a body or predicts a cast.
module engine.client.view.matchview;

import engine.client.naturepage : tellPlan;
import engine.client.state : Picture, SeenUnit;
import engine.client.view.heldplace : tellHeld;
import engine.client.view.moves : Moves;
import engine.client.zones : zonesIn;
import engine.core.time : fromMs, Tick, ticksPerSecond, toMs;
import engine.game.auras : addPassive, addPassives, stackAmount;
import engine.game.collision : CollisionMap;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : attackOnLaunch;
import engine.game.modifiers : isGone;
import engine.game.powers : pointPower, tellPoints;
import engine.game.rules : Rules;
import engine.game.spirits : settle, termsOf;
import engine.game.stats : computeStats;
import engine.game.talents : inRow;
import engine.game.unit;
import engine.game.uses : countMoreUses, countTogether;
import engine.game.world : World;
import engine.protocol.duels : isWatched;
import engine.protocol.whole : WholeKept;
import wire = engine.protocol.messages;
import std.algorithm : all, any, canFind, map, max, min, sort;
import std.array : array;
import std.sumtype : match;
import std.traits : EnumMembers;
import std.typecons : Rebindable;

final class MatchView
{
    World world;
    UnitId own;
    string[] names;
    uint[size_t] launchRequests;        /// own requests by event index, outside the shared game events
    Moves moves;                        /// as of the last time that arrange returned true
    Moves persons;                      /// the same, and whoever has become of another class or alive again is still who they were
    Rebindable!(const CollisionMap) map;    /// of the next area
    private ushort[] ids;
    private UnitId[ushort] indices;
    private Tick[] appeared;            /// when the server showed them, by the local number
    private Tick[] since;               /// and since when it is that one
    private Tick[] began;               /// the last cast of each that was told
    private uint matchId, entered;      /// the tick of the last EnterArea
    private ushort attacking;

    this(const Rules rules, const CollisionMap map)
    {
        this.map = map;
        world = new World(rules, map, rules.tables.matchModes[0].id, 1);
    }

    ushort number(UnitId id) const { return id ? ids[id.value - 1] : 0; }
    UnitId local(ushort id) const { return indices.get(id, UnitId.init); }

    /// The display lists are dense. A wire number may have gaps, especially in stealth.
    bool arrange(const ref Picture picture)
    {
        const fresh = matchId != picture.area.matchId;
        const again = entered != picture.area.tick;
        entered = picture.area.tick;
        /// Is it still the one that had this number? After coming back into the area everybody has just appeared, and only who they are can tell.
        bool stays(ushort id, bool asPerson = false)
        {
            const slot = indices.get(id, UnitId.init).value;
            const seen = id in picture.units;
            if (fresh || !slot || !seen)
                return false;
            const unit = &world.units[slot - 1];
            return again ? names[slot - 1] == seen.name && (asPerson || unit.class_.value == seen.definition) && unit.side == seen.side
                : asPerson ? since[slot - 1] == seen.since : appeared[slot - 1] == seen.appeared;
        }
        if (ids.length == picture.units.length && ids.all!(id => stays(id)))
        {
            foreach (i, id; ids)
            {
                appeared[i] = picture.units[id].appeared;
                since[i] = picture.units[id].since;
                names[i] = picture.units[id].name;
                if (again)
                    began[i] = Tick.init;       // the hands are new too, so a cast that runs is told once more
            }
            return false;
        }
        UnitId[ushort] old, same;
        foreach (id, slot; indices)
        {
            if (stays(id))
                old[id] = slot;
            if (stays(id, true))
                same[id] = slot;
        }
        auto units = world.units;
        const oldBegan = began;
        if (fresh)
        {
            attacking = 0;
            matchId = picture.area.matchId;
            world = new World(world.rules, map, ModeId(picture.area.mode), 1);
        }
        if (attacking !in same)
            attacking = 0;
        ids = picture.units.keys.sort.release;
        indices = null;
        names = null;
        appeared = since = began = null;
        moves.before = persons.before = null;
        world.units = new Unit[ids.length];
        foreach (i, id; ids)
        {
            const seen = &picture.units[id];
            // Whoever stays keeps what update compares with, or all their auras and casts would begin again
            const before = old.get(id, UnitId.init);
            moves.before ~= before;
            persons.before ~= same.get(id, UnitId.init);
            Unit unit;
            if (before)
                unit = units[before.value - 1];
            unit.id = indices[id] = UnitId(cast(uint) i + 1);
            unit.class_ = ClassId(seen.definition);
            unit.side = seen.side;
            unit.level = seen.level;
            unit.apart = isWatched(id);
            world.units[i] = unit;
            names ~= seen.name;
            appeared ~= seen.appeared;
            since ~= seen.since;
            began ~= before && !again ? oldBegan[before.value - 1] : Tick.init;
        }
        own = local(picture.area.you);
        return true;
    }

    void attack(UnitId target)
    {
        attacking = number(target);
        world.unit(own).attacking = target;
    }

    /// Authoritative values, including aura slots and durations. Reconstruct the
    /// local spell modifiers from the same class and effect rows as the server.
    /// BesideTime: that of the place around a duel, or of a duel in it. Whole is what the server keeps of the player's own spirits, vow and nature.
    void update(const ref Picture picture, double serverTime, double besideTime = 0, const WholeKept whole = WholeKept.init)
    {
        world.events = null;
        launchRequests = null;
        const wasOver = world.ended;
        world.ended = picture.match.phase == wire.MatchPhase.over;
        world.now = world.ended ? picture.latest : Tick(max(picture.latest.number, cast(long) serverTime));
        world.lastAuraId = 0;
        if (world.rounds.begins != Tick(picture.match.begins))
            attacking = 0;                      // another round. The death before it may never have been seen
        world.rounds.number = picture.match.round;
        world.rounds.begins = Tick(picture.match.begins);
        world.rounds.won = picture.match.won.dup;
        Start[] starts;
        foreach (i, ref unit; world.units)
        {
            const seen = &picture.units[ids[i]];
            const wasAlive = unit.alive;
            const oldCast = unit.cast_;
            unit.health = seen.vitals.health;
            unit.yielded = seen.flags.has(wire.MoverFlag.yielded) ? Yielded.beaten : Yielded.no;
            unit.alive = unit.health > 0 && !unit.yielded;
            if (unit.inCombat != seen.flags.has(wire.MoverFlag.inCombat))
                unit.combat = unit.inCombat ? null : [CombatLink()];     // with whom, and since when, nobody is told
            if (wasAlive && !unit.alive && !unit.yielded)
                world.emit(UnitDied(unit.id));
            if (auto row = world.rules.secondary(unit.class_))
                unit.powers[row.power].parts = seen.vitals.secondary * powerUnit;
            unit.comboPoints = seen.vitals.comboPoints;
            if (unit.id == own)
            {
                unit.body_ = picture.own.state.body_;
                unit.uses = picture.uses.dup;
                unit.tallies = picture.luck.map!(one => Tally(SpellId(one.spell), one.count, one.latest)).array;
                tellPlan(world, unit, whole.matches, whole.missions);
                unit.cooldowns = null;
                foreach (spell, until; picture.cooldowns)
                    unit.cooldowns ~= Cooldown(SpellId(spell), until);
                unit.globalCooldownEnds = picture.globalEnds;
                unit.attacking = local(attacking);
            }
            else
            {
                unit.cooldowns = null;
                foreach (spell, until; seen.cooldowns)
                    unit.cooldowns ~= Cooldown(SpellId(spell), until);
                place(unit, *seen, unit.apart ? besideTime : serverTime);
            }
            unit.cast_ = Cast.init;
            const cast_ = seen.casting;
            if (cast_.spell && unit.alive && !world.ended)
            {
                unit.cast_ = Cast(SpellId(cast_.spell), local(cast_.target), cast_.end, 0, cast_.end - cast_.start);
                // The same spell again is another cast, and a cast that was delayed is not
                if (unit.id != own && (unit.cast_.spell != oldCast.spell || cast_.began != began[i]))
                    starts ~= startOf(picture, ids[i], cast_.began, CastStarted(unit.id, unit.cast_.spell, unit.cast_.target, toMs(unit.cast_.length)));
                began[i] = cast_.began;
            }
            else if (unit.id != own && oldCast.spell && world.ended &&
                !picture.ended.any!(end => end.caster == ids[i]))
                world.emit(CastStopped(unit.id, oldCast.spell));
            foreach (id; seen.talents[min(unit.talents.length, $) .. $])        // new ones come last
                world.emit(TalentGained(unit.id, TalentId(id)));
            unit.talents = seen.talents.map!(id => TalentId(id)).array;
            unit.planned = seen.planned.map!(id => TalentId(id)).array;
            updateAuras(unit, *seen);
            updateControls(unit, seen.controls);
            const power = world.rules.class_(unit.class_).power, counted = pointPower(world.rules, unit.class_);
            if (counted != power)
                unit.powers[power].parts = seen.vitals.power * powerUnit;
            tellPoints(world, unit, counted, counted == power ? seen.vitals.power : seen.vitals.secondary, unit.id == own && seen.vitals.nextPowerMs
                ? Tick(seen.vitals.tick) + fromMs(seen.vitals.nextPowerMs) : Tick.init);
            unit.stats[Stat.maxHealth] = seen.maxHealth;
            unit.stats[Stat.maxMana] = seen.maxPower;
        }
        tellHeld(world, own, picture.point, picture.returning);
        world.zones = zonesIn(picture, world.now, id => local(id));
        events(picture, starts.sort!((a, b) => a.place < b.place).release);
        if (world.ended && !wasOver)
            world.emit(MatchEnded(picture.match.winner, picture.match.winner >= picture.match.deaths.length));
        if (attacking && (!world.unit(own).alive || !world.unit(local(attacking)).alive))
            attack(UnitId.init);
    }

    /// Everybody else, for a picture between two steps.
    void follow(const ref Picture picture, double serverTime, double besideTime)
    {
        foreach (i, ref unit; world.units)
            if (unit.id != own)
                place(unit, picture.units[ids[i]], unit.apart ? besideTime : serverTime);
    }

    private static void place(ref Unit unit, const ref SeenUnit seen, double time)
    {
        const pose = seen.track.shown(time);
        unit.body_.position = pose.position;
        unit.body_.facing = pose.facing;
        unit.body_.medium = pose.medium;
        unit.body_.airJumped = pose.airJumped;
        unit.body_.velocity = (pose.position - seen.track.shown(time - 1).position) * ticksPerSecond;
    }

    private static void updateControls(ref Unit unit, const ref wire.ControlState seen)
    {
        const at = Tick(seen.tick);
        unit.diminishing = null;
        foreach (ref one; seen.groups)
            unit.diminishing ~= Diminishing(DiminishingId(one.group), one.uses, one.resetsMs == 0, at + fromMs(one.resetsMs));
        unit.lockedBy = SpellId(seen.lockedBy);
        foreach (school; EnumMembers!School)
            unit.lockedUntil[school] = seen.lockedSchools >> school & 1 ? at + fromMs(seen.lockedMs) : Tick.init;
    }

    private void updateAuras(ref Unit unit, const ref SeenUnit seen)
    {
        const previous = unit.auras;
        unit.auras = null;
        unit.auras.reserve(previous.length);
        // Nobody is told the passives of others. Those of a creature follow from its class, and its ring is one of them
        if (unit.id == own || world.rules.tables.creatures.any!((ref const row) => row.class_ == unit.class_))
            addPassives(world, unit);
        foreach (id; unit.talents)
        {
            const def = world.rules.talent(id);
            if (world.rules.isPassive(def.spell))       // the server says when it changes: a client does not know when a fight began
                addPassive(world.rules, unit, def.laterSpell && seen.later.canFind(id.value) ? def.laterSpell : def.spell, world.lastAuraId);
        }
        unit.asleep = unit.talents.any!((id) {
            const terms = termsOf(world.rules, id);
            return terms && terms.sleepsMs && !seen.later.canFind(id.value);
        });
        settle(world.rules, unit, world.lastAuraId);       // the server does the same
        foreach (slot; seen.auras.keys.sort)
        {
            const at = seen.auras[slot];
            const data = at.data;
            Aura aura;
            aura.id = (number(unit.id) << 8) | slot;
            aura.spell = SpellId(data.spell);
            aura.caster = local(data.caster);
            aura.stacks = data.stacks;
            if (data.durationMs)
            {
                aura.ends = at.at + fromMs(data.remainingMs);
                aura.length = fromMs(data.durationMs);
            }
            foreach (ref effect; world.rules.effectsOf(aura.spell))
                if (effect.kind == EffectKind.applyAura && (effect.aura != AuraKind.speedDown || data.slow) && !(aura.caster && isGone(world.rules, world.unit(aura.caster), world.rules.spell(aura.spell), effect)))
                    aura.effects ~= AuraEffect(effect.id, effect.aura == AuraKind.periodicDamage
                        ? data.tickDamage : effect.aura == AuraKind.speedDown ? data.slow : world.rules.spell(aura.spell).maxStacks > 1       // the number of any other is its charges
                        ? stackAmount(world.rules.spell(aura.spell), effect, effect.min, aura.stacks) : effect.min);
            unit.auras ~= aura;
            if (!previous.any!(a => a.id == aura.id && a.spell == aura.spell && a.ends == aura.ends))
                world.emit(AuraApplied(unit.id, aura.caster, aura.spell));
        }
        if (unit.id == own)
        {
            unit.stats = computeStats(world.rules, unit);
            unit.moreUses = countMoreUses(world.rules, unit);
            unit.together = countTogether(world.rules, unit);
        }
    }

    /// Where it was heard. One that already ran when its caster was first shown comes before all else.
    private static Start startOf(const ref Picture picture, ushort caster, Tick began, CastStarted event)
    {
        foreach_reverse (i, ref one; picture.begun)     // the last: broken off and begun again within one step of the server they have the same tick
            if (one.caster == caster && one.began == began)
                return Start(event, i + 1, one.ends, one.hits);
        return Start(event);
    }

    private void events(const ref Picture picture, const Start[] starts)
    {
        foreach (ref change; picture.removed)
        {
            const target = local(change.unit);
            if (!target)
                continue;
            static foreach (name; __traits(allMembers, AuraEnd))
                if (change.change == __traits(getMember, wire.AuraChange, name))
                    world.emit(AuraRemoved(target, local(change.caster), SpellId(change.spell),
                        __traits(getMember, AuraEnd, name)));
        }
        foreach (ref gone; picture.zonesGone)
            if (gone.by)
                world.emit(ZoneTaken(gone.zone, local(gone.by)));
        foreach (ref answer; picture.answers)
            if (answer.result != wire.CastResult.done && answer.result != wire.CastResult.dropped)
                world.emit(CastFailed(own, SpellId(answer.spell), failureOf(answer.result), answer.request));

        // All three messages use the same ordered channel. Their ticks can be equal.
        size_t nextHit, nextStart;
        void begin(size_t ends)
        {
            for (; nextStart < starts.length && starts[nextStart].ends <= ends; ++nextStart)
            {
                hits(picture.hits[nextHit .. starts[nextStart].hits]);
                nextHit = starts[nextStart].hits;
                world.emit(starts[nextStart].event);
            }
        }
        foreach (i, ref end; picture.ended)
        {
            begin(i);
            hits(picture.hits[nextHit .. picture.hitsBeforeEnd[i]]);
            nextHit = picture.hitsBeforeEnd[i];
            const caster = local(end.caster), target = local(end.target);
            if (!caster)
                continue;
            const spell = SpellId(end.spell);
            if (end.how == wire.CastEnd.launched)
            {
                if (picture.endRequests[i])
                    launchRequests[world.events.length] = picture.endRequests[i];
                world.emit(CastLaunched(caster, spell, target));
                if (caster == own)
                {
                    attackOnLaunch(world.unit(own), world.rules.spell(spell), target);
                    attacking = number(world.unit(own).attacking);
                }
            }
            else if (end.how == wire.CastEnd.triggered)
                world.emit(SpellTriggered(caster, spell, target));
            else
                world.emit(CastStopped(caster, spell, local(end.by)));
        }
        begin(picture.ended.length);
        hits(picture.hits[nextHit .. $]);
    }

    private void hits(const(wire.CombatHit)[] received)
    {
        foreach (ref hit; received)
        {
            const source = local(hit.source), target = local(hit.target);
            if (!target)
                continue;
            const spell = SpellId(hit.spell);
            const outcome = outcomeOf(hit.outcome);
            const periodic = hit.flags.has(wire.HitFlag.periodic);
            // What only hurts has not landed on whom it heals: whoever is paid for a blow does not flinch.
            const paid = hit.flags.has(wire.HitFlag.heal) && world.rules.isHarmful(spell)
                && !world.rules.effectsOf(spell).any!(effect => effect.kind == EffectKind.heal || effect.kind == EffectKind.healPercent);
            if (spell && !periodic && !paid)
                world.emit(SpellLanded(source, target, spell, outcome, 0, hit.flags.has(wire.HitFlag.triggered)));
            if (hit.flags.has(wire.HitFlag.heal))
                world.emit(Healed(source, target, spell, hit.amount, hit.overkill, outcome, periodic));
            else if (!spell || periodic || outcome.landed && (hit.amount || hit.absorbed || hit.overkill))
            {
                Schools schools;
                schools.bits = hit.schools;
                world.emit(Damaged(source, target, spell, schools, outcome, periodic, hit.amount, hit.absorbed,
                    hit.overkill, hit.flags.has(wire.HitFlag.offHand) ? Hand.off : Hand.main));
            }
        }
    }
}

/// A cast of somebody else, and how much was heard before it.
private struct Start
{
    CastStarted event;
    size_t place, ends, hits;
}

private CastFailure failureOf(wire.CastResult result)
{
    static foreach (name; __traits(allMembers, CastFailure))
        static if (name != "none")
            if (result == __traits(getMember, wire.CastResult, name))
                return __traits(getMember, CastFailure, name);
    assert(0);
}

private Outcome outcomeOf(wire.HitOutcome result)
{
    final switch (result)
    {
        static foreach (name; __traits(allMembers, Outcome))
        case __traits(getMember, wire.HitOutcome, name): return __traits(getMember, Outcome, name);
    }
}
