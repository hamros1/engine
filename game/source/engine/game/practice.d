/// One computer opponent operating its own controls. It gives the same commands as a player and cannot see anybody else's.
module engine.game.practice;

public import engine.game.practicedefs;
import engine.game.perils : helpsToStop, isKept, isStoppable, mustGo, shadowOver;
import engine.game.practicecombo : Combo, Now;
import engine.game.practiceways : borrowedBy, breaksByStep, counters, goesSomewhere, isDangerous, isForbidden, isTooSoon, leftBehind, nextStun, open, picksOf, reachOf, ringNow, RingSeen, seesLine, stuns, suitsRing, towards;
import engine.core.math : length, Vec3;
import engine.core.random : Random;
import engine.core.time : fromMs, Ticks, ticksPerSecond;
import engine.game.auras : hasAura, strongest;
import engine.game.cast_ : cooldownEnds, whyNot;
import engine.game.control : Button, MoveInput, moveOf;
import engine.game.controlling : elsewhere, takesOut, wakes;
import engine.game.defs : AuraKind, DisplaceDirection, SpellFlag, SpellId, Stat;
import engine.game.events : CastFailure;
import engine.game.forms : baseOf, buttonsOf, current, isLit, isStandIn;
import engine.game.rounds : isBreak;
import engine.game.rules : isSteered, Rules;
import engine.game.channel : heldBy;
import engine.game.helpless : isHelpless;
import engine.game.hit : isOpen;
import engine.game.marks : marksOn;
import engine.game.midcast : goesOn;
import engine.game.mind : Mind;
import engine.game.sight : isSmoked;
import engine.game.space : canSee, distance, limitsOf, mayAttack, mayHelp, rangeOf;
import engine.game.step : Command, StopAttack, StopCasting, UseSpell;
import engine.game.unit : Unit, UnitId;
import engine.game.world : World;
import std.algorithm : any, canFind, count, filter, find, map, max, min, sort;
import std.array : array;
import std.math : atan2, cos, PI, sin;

/// What a person at the screen knows of one moment.
private struct Seen
{
    bool visible, open;
    RingSeen ring;                  /// of an enemy who learns
    Vec3 position;
    SpellId spell;                  /// what the enemy winds up, if it can hurt
    long elapsed, length;           /// of its bar, in steps
    bool hurt, stunned, rooted, slowed, hot, full;  /// of its own body. hot: at least 60% of its power, full: all of it
    UnitId weakest, weakestFriend;  /// on its side, with the least health, and the same without itself
    int weakestPercent = 100, friendPercent = 100;
}

final class Practice : Mind
{
    private PracticeDef row;
    private PracticeMoveDef[] moves;
    private Combo combo;
    private const(PracticeMoveDef)[] every; /// of all classes: a borrowed button is pressed as by whoever it comes from
    private Random random;
    private uint request, attempt;
    private Ticks cancelAt;
    private bool feinted;           /// the next press is not another wind-up, if there is a choice
    private Seen[] past;            /// the oldest first, never more than the reaction needs
    private bool answering;         /// an enemy's bar is being watched
    private int answerPercent;
    private bool chosen;            /// its talents, in this match
    private bool hides;
    private Vec3 shelter;
    private Command[2] commands;    // steering and at most one press
    private int turn = 1;           /// the side on which it walks around things

    this(PracticeDef row, const PracticeMoveDef[] all, const Rules rules, Random random)
    {
        this.row = row;
        this.random = random;
        every = all;
        foreach (ref move; all)
            if (move.practice == row.id)
                moves ~= move;
        moves.sort!((a, b) => a.order < b.order);
        combo = Combo(moves.filter!(move => move.when == When.inCombo).map!(move => move.spell).array);
        moves = moves.filter!(move => move.when != When.inCombo).array;
        check(rules);
    }

    /// Whether its rows still fit the rules.
    void check(const Rules rules) const
    {
        import std.conv : text;
        import std.exception : enforce;

        const name = text("practice row ", row.id);
        enforce(row.feintPercent <= 100 && row.cancelFromPercent > 0 && row.cancelFromPercent <= row.cancelToPercent
            && row.cancelToPercent < 100, name ~ " needs a chance and an interval inside the cast");
        enforce(row.reactMs > 0 && row.reactMs <= 2000 && row.hurtPercent <= 100, name ~ " needs a time to react and a share of health");
        enforce(row.slowPercent > 0 && row.slowPercent <= 100, name ~ " needs a slow that is worth an escape");
        enforce(moves.any!(move => move.when == When.ready && rules.isHarmful(move.spell) && rules.needsTarget(move.spell)),
            name ~ " needs an attack that is ready");
        combo.check(rules, name);
        const mine = every.filter!(move => move.practice == row.id).array;
        foreach (ref move; mine)
        {
            enforce(mine.count!(other => other.order == move.order) == 1, text(name, " has two moves with the order ", move.order));
            enforce(buttonsOf(rules, row.class_, 80).canFind(move.spell), text(name, " does not know the spell of move ", move.order));
        }
    }

    /// Keep the random stream across rematches, never an old plan.
    void reset() @safe
    {
        request = attempt = 0;
        cancelAt = Ticks.init;
        past = null;
        feinted = answering = hides = chosen = false;
        combo.reset();
    }

    Command[] think(const World world, UnitId self, UnitId enemy, bool fights)
    {
        const unit = world.unit(self);
        if (!unit.alive)
            return null;
        enemy = combo.staysWith(world, unit, enemy);
        if (fights && !chosen)              // before anything else. It does not use up the dice for the fight
        {
            chosen = true;
            return picksOf(world, unit, random);
        }
        foreach (spell; borrowedBy(world.rules, unit))
            if (!moves.any!(move => move.spell == spell))
                foreach (move; every.find!(move => move.spell == spell)[0 .. 1])
                    moves = move ~ moves;
        if (isBreak(world))             // and what it saw in the last round is gone
        {
            past = null;
            answering = hides = feinted = false;
            return null;
        }
        Seen seen;
        if (fights)
            seen = remember(world, unit, world.unit(enemy));
        else
            past = null;
        if (unit.attacking && hasAura(world, world.unit(unit.attacking), AuraKind.lost))       // also in the middle of a cast or a hold
            return press(self, still(unit.body_.facing), StopAttack());
        if (!seen.visible && !takesOut(world, unit))
        {
            answering = hides = feinted = false;
            return unit.isCasting ? press(self, still(unit.body_.facing), StopCasting(unit.cast_.request))
                : steer(self, still(unit.body_.facing));
        }
        const to = seen.position - unit.body_.position;
        const facing = to.x || to.y ? cast(float) atan2(to.y, to.x) : unit.body_.facing;
        Vec3 aside;
        if (mustGo(world, unit, row.reactMs, aside) || seesLine(world, unit, row.reactMs, aside))
            return steer(self, aside == unit.body_.position ? still(facing) : towards(world, unit.body_.position, aside, turn));
        const gap = length(to);
        const answers = watch(seen);
        const frozen = isForbidden(world, unit, row.reactMs, AuraKind.noSteps) || shadowOver(world, unit, row.reactMs).within, quiet = isForbidden(world, unit, row.reactMs, AuraKind.noUse);
        SpellId next;
        const plan = quiet || !fights ? Now.nothing : combo.next(world, unit, enemy, row.reactMs, next);
        if (plan == Now.presses)
            return press(self, still(facing), UseSpell(next, enemy, ++request));
        if (plan != Now.nothing)
            return plan == Now.waits ? steer(self, still(facing)) : press(self, still(facing), StopCasting(unit.cast_.request));
        MoveInput dance(SpellId spell) => frozen ? still(facing) : kite(world, unit, spell, seen.position, facing, gap);
        if (unit.isCasting)
        {
            // Ours: a deadly cast must be stopped, also when that wakes somebody who sleeps beside it
            if (quiet || !(fights && isStoppable(world, world.unit(enemy), row.reactMs)) && wakes(world, unit, unit.cast_.target, unit.cast_.spell))
                return press(self, still(facing), StopCasting(unit.cast_.request));
            if (!frozen && fights && goesOn(world, unit))       // away from whoever stands close, and the cast comes along
                foreach (ref move; moves)
                    if (world.rules.spell(move.spell).flags.has(SpellFlag.keepsCast) && fits(world, unit, enemy, seen, move, move.spell, gap, answers)
                        && whyNot(world, unit, move.spell, enemy, false) == CastFailure.none)
                        return press(self, still(facing), UseSpell(move.spell, enemy, ++request));
            // What is held lands while the enemy is still open
            if (unit.cast_.ripe.number && unit.cast_.ripe <= world.now && seen.open)
                return press(self, still(facing), UseSpell(unit.cast_.spell, enemy, ++request));
            if (takesOut(world, unit) || !cancels(world, unit))        // nobody feints with that: the one who could answer looks elsewhere
                return steer(self, dance(unit.cast_.spell));
            feinted = true;
            return press(self, still(facing), StopCasting(unit.cast_.request));
        }

        if (const held = heldBy(world, self).spell)
            if (!seen.hurt && !answers)
                return steer(self, dance(held));
        auto movement = frozen ? still(facing) : walk(world, unit, seen, facing, gap);
        if (quiet)
            return steer(self, movement);
        UnitId aside_;
        if (const spell = seen.weakestPercent < 50 && row.heals ? SpellId.init : elsewhere(world, unit, enemy, row.reactMs, aside_))    // ours: healing comes first
        {
            const way = world.unit(aside_).body_.position - unit.body_.position, look = still(cast(float) atan2(way.y, way.x));
            return whyNot(world, unit, spell, aside_, false) == CastFailure.none ? press(self, look, UseSpell(spell, aside_, ++request)) : steer(self, look);
        }
        enum float stride = 1;          // ours, yards
        if (isDangerous(world, unit, row.reactMs, unit.body_.position + Vec3(cos(movement.facing), sin(movement.facing), 0) * stride) && movement.buttons.has(Button.forward))
            movement = still(facing);   // it waits at the edge
        const inDanger = gap > world.rules.combat.meleeReachMin && isDangerous(world, unit, row.reactMs, seen.position);
        const wary = hides || flees(world, unit, gap, world.rules.combat.meleeReachMin);
        const now = moves.map!(move => current(world, unit, move.spell)).array;
        const hurries = isStoppable(world, world.unit(enemy), row.reactMs) && moves.any!(move => helpsToStop(world, unit, world.unit(enemy), current(world, unit, move.spell), now)
            && whyNot(world, unit, current(world, unit, move.spell), enemy, false) == CastFailure.none);
        // After a fake first look for something without a wind-up.
        // What stands in for a move that cannot be paid for comes after all other moves, whatever that one waits for.
        foreach (last; [false, true])
        foreach (anything; feinted ? [false, true] : [true])
            foreach (known; moves)
            {
                const form = current(world, unit, known.spell);
                if (isStandIn(world, unit, form) != last)
                    continue;
                const move = PracticeMoveDef(known.id, known.practice, known.order, form, last ? When.ready : known.when);
                const spell = world.rules.spell(move.spell);
                auto carries = world.rules.displacement(move.spell);
                if (frozen && goesSomewhere(world, unit, move.spell)
                    || inDanger && (spell.leapsFrom || carries && carries.direction == DisplaceDirection.towardTarget))
                    continue;
                if (spell.flags.has(SpellFlag.tooEarly) || spell.castMs && (!anything || wary && breaksByStep(world.rules, move.spell)) || !(hurries ? helpsToStop(world, unit, world.unit(enemy), move.spell, now) : fits(world, unit, enemy, seen, move, known.spell, gap, answers)))
                    continue;
                MoveInput travel;
                if (auto effect = world.rules.displacement(move.spell))
                    if (isSteered(effect.direction))
                    {
                        const ahead = move.when == When.enemyFar;
                        if (ahead && gap < effect.travelDistance)
                            continue;       // it would land behind the enemy
                        travel.facing = facing;
                        travel.buttons.add(ahead ? Button.forward : Button.back);
                    }
                UnitId whom = enemy;
                float look = facing;
                if (world.rules.helps(move.spell))
                {
                    whom = spell.flags.has(SpellFlag.othersOnly) ? seen.weakestFriend : seen.weakest;
                    if (!whom || !world.unit(whom).alive)
                        continue;
                    const way = world.unit(whom).body_.position - unit.body_.position;
                    if (whom != self)
                        look = cast(float) atan2(way.y, way.x);
                }
                const reason = whyNot(world, unit, move.spell, whom, false, false, travel);
                if (reason == CastFailure.moving || reason == CastFailure.notFacing)
                    return steer(self, still(look));        // stand and look first
                if (!frozen && whom != enemy && (reason == CastFailure.outOfRange || reason == CastFailure.notInSight) && distance(unit, world.unit(whom)) > spell.minRange)
                    return steer(self, towards(world, unit.body_.position, world.unit(whom).body_.position, turn));
                if (reason != CastFailure.none)
                    continue;
                feinted = false;
                if (movement.facing != look)
                    movement = still(look);
                return press(self, movement, UseSpell(move.spell, whom, ++request, 0, travel));
            }
        return steer(self, movement);
    }

    private static MoveInput still(float facing)
    {
        MoveInput input = {facing: facing};
        return input;
    }

    /// Whatever may be cast on the move is cast backing away, or by whoever fights at arm's length while following.
    private MoveInput kite(const World world, const ref Unit unit, SpellId spell, Vec3 enemy, float facing, float gap)
    {
        enum float enough = 20, look = 2;   // ours, yards
        MoveInput input = {facing: facing};
        if (meleeFighter(world.rules) && !breaksByStep(world.rules, spell))
            return walkUp(world, unit.body_.position, enemy, facing, gap);
        const behind = unit.body_.position - Vec3(cos(facing), sin(facing), 0) * look;
        if (!breaksByStep(world.rules, spell) && gap < enough && open(world, unit.body_.position, behind))
            input.buttons.add(Button.back);
        return input;
    }

    private Command[] steer(UnitId self, MoveInput movement)
    {
        commands[0] = Command(self, typeof(Command.action)(moveOf(movement)));
        return commands[0 .. 1];
    }

    private Command[] press(T)(UnitId self, MoveInput movement, T action)
    {
        steer(self, movement);
        commands[1] = Command(self, typeof(Command.action)(action));
        return commands[];
    }

    /// Notes this step and returns the one that has reached the mind by now.
    private Seen remember(const World world, const ref Unit unit, const ref Unit target)
    {
        Seen now = {hurt: unit.health * 100L <= unit.stat(Stat.maxHealth) * row.hurtPercent, stunned: isHelpless(world, unit),
            rooted: hasAura(world, unit, AuraKind.root), slowed: !hasAura(world, unit, AuraKind.unslowed) && strongest(world, unit, AuraKind.speedDown) >= row.slowPercent};
        const power = world.rules.class_(unit.class_).power;
        now.hot = unit.powers[power].whole * 5 >= world.maximumOf(unit, power) * 3;
        now.full = unit.powers[power].whole >= world.maximumOf(unit, power);
        foreach (ref friend; world.units)
            if (mayHelp(unit, friend))
            {
                const percent = cast(int)(friend.health * 100L / cast(long) friend.stat(Stat.maxHealth));
                if (!now.weakest || percent < now.weakestPercent)
                {
                    now.weakest = friend.id;
                    now.weakestPercent = percent;
                }
                if (friend.id != unit.id && (!now.weakestFriend || percent < now.friendPercent))
                {
                    now.weakestFriend = friend.id;
                    now.friendPercent = percent;
                }
            }
        now.visible = mayAttack(unit, target) && canSee(world, unit, target);
        if (now.visible)
        {
            now.position = target.body_.position;
            now.open = isOpen(world, target);
            now.ring = ringNow(world, target);
            if (target.isCasting && world.rules.isHarmful(target.cast_.spell))
            {
                now.spell = target.cast_.spell;
                now.length = target.cast_.length.count;
                now.elapsed = now.length - (target.cast_.ends - world.now).count;
            }
        }
        past ~= now;
        if (past.length <= fromMs(row.reactMs).count)
            return Seen.init;
        const known = past[0];
        past = past[1 .. $];
        return known;
    }

    /// Is it time to answer the enemy's bar? Nobody knows a fake, so the moment is drawn from the part in which it fakes itself.
    private bool watch(const ref Seen seen)
    {
        if (!seen.spell)
        {
            answering = hides = false;
            return false;
        }
        if (!answering)
        {
            answering = true;
            answerPercent = random.between(0, row.cancelToPercent);
        }
        return seen.elapsed * 100 >= seen.length * answerPercent;
    }

    /// Choose once, only on seeing our own actual bar. Count progress after any pushback.
    private bool cancels(const World world, const ref Unit unit)
    {
        const active = unit.cast_;
        if (!active.request || active.request != request)
            return false;
        enum shortest = 1000;           // ours, ms: nobody feints with a blow that is almost out
        if (active.length <= fromMs(shortest))
            return false;
        const left = active.ends - world.now;
        if (attempt != active.request)
        {
            attempt = active.request;
            cancelAt = Ticks.init;
            const low = (active.length.count * row.cancelFromPercent + 99) / 100;
            const high = active.length.count * row.cancelToPercent / 100;
            if (low <= high && random.percent(row.feintPercent))
                cancelAt = Ticks(random.between(cast(int) low, cast(int) high));
        }
        // Commands are for the next step, before cast completion.
        return cancelAt.count && active.length.count - left.count + 1 >= cancelAt.count;
    }

    private bool fits(const World world, const ref Unit unit, UnitId enemy, const ref Seen seen,
        const ref PracticeMoveDef move, SpellId baseSpell, float gap, bool answers) const
    {
        const close = gap <= world.rules.combat.meleeReachMin;
        if (combo.saves(world, unit, enemy, move.spell) || wakes(world, unit, enemy, move.spell) || !suitsRing(world.rules, seen.ring, seen.open, move.spell) || isTooSoon(world, unit, world.unit(enemy), move.spell)
            || isKept(world, unit, world.unit(enemy), move.spell, moves.map!(one => current(world, unit, one.spell)).array))
            return false;
        Vec3 left;
        if (leftBehind(world, unit, move.spell, left))      // go back when it helps
            return seen.stunned && isHelpless(world, unit) || seen.hurt && length(left - unit.body_.position) > 8;     // ours, yards
        final switch (move.when)
        {
            case When.enemyCasts:   // a counter lasts only so long
                return answers && (!counters(world.rules, move.spell)
                    || seen.length - seen.elapsed - fromMs(row.reactMs).count <= fromMs(world.rules.spell(move.spell).durationMs).count * 3 / 4);
            case When.inCombo: return false;
            case When.enemyClose: return close;
            case When.enemyFar: return !close;
            case When.hurt: return seen.hurt;
            case When.friendHurt, When.friendInDanger:
                enum hurt = 80, inDanger = 50;      // ours, percent of health
                const alone = world.rules.spell(move.spell).flags.has(SpellFlag.othersOnly);
                const whom = alone ? seen.weakestFriend : seen.weakest;
                return (alone ? seen.friendPercent : seen.weakestPercent) < (move.when == When.friendHurt ? hurt : inDanger)
                    && !world.unit(whom).auras.any!(aura => aura.caster == unit.id && (aura.spell == move.spell || aura.spell == baseOf(world.rules.spell(move.spell))) && aura.stacks >= world.rules.spell(aura.spell).maxStacks);
            case When.primed:
                enum enough = 4;                    // ours, marks
                if (const wanted = world.rules.spell(move.spell).marks)
                    return marksOn(world, unit.id, world.unit(enemy)) >= min(enough, wanted);
                import engine.game.effects : hasWhatIsSpent;
                return hasWhatIsSpent(world, unit.id, world.unit(enemy), move.spell);
            case When.enemyOpen: return seen.open && gap <= reachOf(world, unit, move.spell);
            case When.slowed: return seen.rooted || seen.slowed && wantsToMove(world, unit, gap);
            case When.hot: return seen.hot;
            case When.full:         // of the points that the move takes, but for one, or else of its class's power
                const paid = world.rules.spell(move.spell).power;
                return (world.rules.powers[paid].pointMs ? unit.powers[paid].whole + 1 >= world.maximumOf(unit, paid) : seen.full) && gap <= reachOf(world, unit, move.spell);
            case When.lit: return isLit(world, unit, move.spell) && gap <= reachOf(world, unit, move.spell);
            case When.changed: return move.spell != baseSpell && gap <= reachOf(world, unit, move.spell);
            case When.betweenSetups: return nextStun(world, unit, moves) > fromMs(world.rules.spell(move.spell).cooldownMs) && gap <= reachOf(world, unit, move.spell);
            case When.stunned: return seen.stunned && isHelpless(world, unit);
            case When.ready:        // not again while the last one still works
                return !world.unit(enemy).auras.any!(aura => aura.caster == unit.id && aura.spell == move.spell)
                    && !(move.spell != baseSpell && unit.auras.any!(aura => aura.caster == unit.id && aura.spell == baseSpell))     // what the button gave would end
                    && !(seen.open && world.rules.forcesTarget(move.spell));     // nor out of an opening
        }
    }

    /// Does it fight with what only reaches a neighbour?
    private bool meleeFighter(const Rules rules) const
    {
        return moves.any!(move => move.when == When.ready && rules.spell(move.spell).flags.has(SpellFlag.meleeRange));
    }

    /// Does it want to reach its enemy, or to get away from them? The same distances as in walk.
    private bool wantsToMove(const World world, const ref Unit unit, float gap) const
    {
        const reach = world.rules.combat.meleeReachMin;
        return meleeFighter(world.rules) ? gap > reach : gap <= 2 * reach || gap > farthest(world, unit) - reach;
    }

    private MoveInput walk(const World world, const ref Unit unit, const ref Seen seen, float facing, float gap)
    {
        const at = unit.body_.position;
        MoveInput stand = {facing: facing};
        const melee = meleeFighter(world.rules);
        const reach = world.rules.combat.meleeReachMin;
        const speed = world.rules.movement.runSpeed;
        if (seen.spell && !hides && !(melee && gap <= reach) && !world.rules.spell(seen.spell).flags.has(SpellFlag.meleeRange) && !world.rules.isEverywhere(seen.spell))
        {
            const spent = seen.elapsed + past.length;       // a cast that was delayed can be over its first length
            hides = findShelter(world, at, seen, spent < seen.length ? speed * (seen.length - spent) / ticksPerSecond : 0);
        }
        if (hides)
            return length(shelter - at) < speed / ticksPerSecond ? stand : towards(world, at, shelter, turn);

        const eyes = Vec3(0, 0, world.rules.movement.bodyHeight);
        const clear = world.map.isClear(at + eyes, seen.position + eyes) && !isSmoked(world, at, seen.position);
        if (!clear)
            return towards(world, at, seen.position, turn);
        if (melee)
            return walkUp(world, at, seen.position, facing, gap);
        if (gap > farthest(world, unit) - reach)
            return towards(world, at, seen.position, turn);
        if (flees(world, unit, gap, 2 * reach))
            return towards(world, at, at + (at - seen.position), turn);
        return stand;
    }

    /// So near that whoever runs is still in reach when it is noticed.
    private MoveInput walkUp(const World world, Vec3 at, Vec3 enemy, float facing, float gap)
    {
        const near = max(1.0f, world.rules.combat.meleeReachMin - world.rules.movement.runSpeed * row.reactMs / 1000);
        return gap > near ? towards(world, at, enemy, turn) : still(facing);
    }

    /// Whoever fights from afar runs from a neighbour, unless something holds it.
    private bool flees(const World world, const ref Unit unit, float gap, float within) const
    {
        return gap <= within && !meleeFighter(world.rules) && !limitsOf(world, unit).held;
    }

    /// From where all its attacks reach.
    private float farthest(const World world, const ref Unit unit) const
    {
        float result = float.max;
        foreach (ref move; moves)
            if (move.when == When.ready && world.rules.needsTarget(move.spell))
                result = min(result, rangeOf(world, unit, world.rules.spell(move.spell)));
        return result;
    }

    /// The nearest place that the enemy's eyes do not reach and that can be reached in time.
    private bool findShelter(const World world, Vec3 at, const ref Seen seen, float within)
    {
        enum directions = 24, spacing = 0.5f;       // ours, how finely it looks around
        const eyes = Vec3(0, 0, world.rules.movement.bodyHeight);
        for (float far = 0; far <= within; far += spacing)
            foreach (i; 0 .. directions)
            {
                const angle = i * 2 * PI / directions;
                const place = at + Vec3(cos(angle), sin(angle), 0) * far;
                if (!world.map.isClear(seen.position + eyes, place + eyes) && open(world, at, place))
                {
                    shelter = place;
                    return true;
                }
            }
        return false;
    }
}
