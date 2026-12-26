/// What the partner knows of the ground and of its own spells, without a plan or memory.
module engine.game.practiceways;

import engine.core.math : dot, length, normalized, Vec3;
import engine.core.time : fromMs, Ticks;
import engine.game.auras : hasAura;
import engine.game.control : Button, MoveInput;
import engine.game.defs : AuraKind, CastBreak, ChoiceMoment, Shape, SpellId, ZoneShape, ZoneStart, TalentId;
import engine.game.lessons : isFull, learntBy, lessonOf;
import engine.core.random : Random;
import engine.game.practicedefs : PracticeDef, PracticeMoveDef;
import engine.game.rules : Rules;
import engine.game.step : ChooseTalent, Command;
import engine.game.talents : ChoiceFailure, isVow, whyNotChoose;
import engine.game.unit : Unit, UnitId;
import engine.game.world : World;
import engine.game.zones : inside;
import std.algorithm : any, canFind, filter, max, min;
import std.array : array;
import std.math : atan2, cos, PI, sin;

/// Room for the body, also along a wall that it touches, above what it can step on.
package bool open(const World world, Vec3 from, Vec3 to)
{
    const rules = world.rules.movement;
    const way = to - from;
    if (length(way) < 0.001f)
        return true;
    const side = normalized(Vec3(-way.y, way.x, 0)) * (rules.bodyRadius * 0.9f);
    const up = Vec3(0, 0, rules.stepHeight + 0.1f);
    foreach (offset; [Vec3.init, side, side * -1])
        if (!world.map.isClear(from + offset + up, to + offset + up))
            return false;
    return true;
}

/// Does a step end the wind-up or the hold of this spell, now or later?
package bool breaksByStep(const Rules rules, SpellId spell)
{
    return rules.spell(spell).castBreaks.has(CastBreak.move);
}

/// Does it wait for a blow and answer it?
package bool counters(const Rules rules, SpellId spell)
{
    return rules.effectsOf(spell).any!(effect => effect.aura == AuraKind.counter);
}

/// The place that this unit left behind and may return to with the same spell, if there is one.
package bool leftBehind(const World world, const ref Unit unit, SpellId spell, out Vec3 at)
{
    foreach (ref zone; world.zones)
        if (zone.owner == unit.id && world.rules.zone(zone.def).spell == spell && world.rules.zone(zone.def).returns)
        {
            at = zone.at;
            return true;
        }
    return false;
}

/// How far a move finds somebody, aimed or all around. What only concerns oneself always does.
package float reachOf(const World world, const ref Unit unit, SpellId spell)
{
    import engine.game.space : rangeOf;
    float far = rangeOf(world, unit, world.rules.spell(spell));
    foreach (ref effect; world.rules.effectsOf(spell))
        far = max(far, effect.targets.radius);
    return far ? far : float.max;
}

/// Will something strike there that an enemy has laid down, and has it been there long enough to be seen?
package bool isDangerous(const World world, const ref Unit unit, uint reactMs, Vec3 at)
{
    return world.zones.any!((ref const zone) => zone.side != unit.side && world.now - zone.begins >= fromMs(reactMs)
        && world.rules.zone(zone.def).endSpell && inside(world.rules.zone(zone.def), zone, at));
}

/// Does an enemy's line lie there, and has it had the time to see that? Then the nearest way out, or this place until it is over.
package bool seesLine(const World world, const ref Unit unit, uint reactMs, out Vec3 aside)
{
    enum float margin = 0.5f;       // ours, yards beyond the edge
    const at = unit.body_.position;
    foreach (ref zone; world.zones)
    {
        const def = world.rules.zone(zone.def);
        if (def.shape != ZoneShape.line && !def.endSpell || zone.side == unit.side || world.now - zone.begins < fromMs(reactMs))
            continue;
        if (def.shape != ZoneShape.line)
        {
            const way = Vec3(at.x - zone.at.x, at.y - zone.at.y, 0);
            const outwards = length(way) > 0 ? way / length(way) : Vec3(1, 0, 0);
            foreach (turned; [0.0f, 0.7f, -0.7f, 1.4f, -1.4f, 2.1f, -2.1f, 2.8f])       // ours, radians: the shortest way out that is free
            {
                aside = zone.at + Vec3(outwards.x * cos(turned) - outwards.y * sin(turned), outwards.x * sin(turned) + outwards.y * cos(turned), 0) * (def.radius + margin);
                if (open(world, at, aside))
                    break;
            }
            if (def.innerRadius && (length(way) * 2 < def.innerRadius + def.radius || !open(world, at, aside)))     // out of a ring to the inside
            {
                aside = zone.at + outwards * (def.innerRadius - margin);
                if (world.zones.any!((ref const first) => first.side != unit.side && first.ends < zone.ends && world.rules.zone(first.def).endSpell
                    && inside(world.rules.zone(first.def), first, aside)))
                    aside = zone.at + outwards * (def.innerRadius + margin);       // as soon as it is free there
            }
            if (inside(def, zone, at) && open(world, at, aside))
                return true;
            continue;
        }
        aside = at;
        import engine.game.space : stretchOf;
        if (!inside(def, zone, at, world.exists(zone.owner) ? stretchOf(world, world.unit(zone.owner), world.rules.spell(def.spell)) : 0))
        {
            if (def.start == ZoneStart.launched)
                continue;       // it stays where it is
            return true;
        }
        const left = Vec3(-sin(zone.facing), cos(zone.facing), 0);
        const across = dot(at - zone.at, left);
        foreach (sign; across < 0 ? [-1, 1] : [1, -1])
        {
            aside = at + left * (sign * (def.width / 2 + margin) - across);
            if (open(world, at, aside))
                return true;
        }
        return true;
    }
    return false;
}

/// The ring of somebody who learns, as it looked at one moment.
package struct RingSeen
{
    bool learns, full, guarded;     /// guarded: it waits for a blow to answer, or winds that up
    SpellId knows;
    ubyte teeth;
}

/// What a person at the screen knows of one moment.
package struct Seen
{
    bool visible, open;
    RingSeen ring;                  /// of an enemy who learns
    Vec3 position;
    SpellId spell;                  /// what the enemy winds up, if it can hurt
    long elapsed, length;           /// of its bar, in steps
    bool hurt, stunned, rooted, slowed, hot, full;  /// of its own body. hot: at least 60% of its power, full: all of it
    UnitId weakest, weakestFriend;  /// on its side, with the least health, and the same without itself
    int weakestPercent = 100, friendPercent = 100;

    /// Another enemy than in that moment: nothing is left of what the former one did, and this one is where they are now.
    void turnTo(const Seen now) @safe
    {
        visible = now.visible;
        position = now.position;
        open = false;
        ring = RingSeen.init;
        spell = SpellId.init;
        elapsed = length = 0;
    }
}

/// What there is to see in this step, of itself and of the enemy.
package Seen lookAt(const World world, const ref Unit unit, const ref Unit target, const PracticeDef row)
{
    import engine.game.auras : strongest;
    import engine.game.defs : Stat;
    import engine.game.helpless : isHelpless;
    import engine.game.hit : isOpen;
    import engine.game.space : canSee, mayAttack, mayHelp;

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
    return now;
}

package RingSeen ringNow(const World world, const ref Unit target)
{
    RingSeen seen = {learns: lessonOf(world, target) !is null};
    if (!seen.learns)
        return seen;
    seen.guarded = hasAura(world, target, AuraKind.counter) || target.isCasting && counters(world.rules, target.cast_.spell);
    if (const knows = learntBy(world, target))
    {
        seen.knows = knows.spell;
        seen.teeth = knows.stacks;
        seen.full = isFull(world, *lessonOf(world, target), knows);
    }
    return seen;
}

/// Against somebody who learns: fill its ring with one kind, break it with a stun or with another kind, and keep the great blow for the opening.
package bool suitsRing(const Rules rules, const RingSeen ring, bool isOpen, SpellId spell)
{
    if (!ring.learns || !rules.isHarmful(spell) && !rules.zonesOf(spell).length || isOpen)
        return true;
    SpellId kind;
    foreach (ref row; rules.tables.spellKinds)
        if (row.kind && rules.strikesWith(spell, row.spell))
            foreach (ref lesson; rules.tables.lessonKinds)
                if (lesson.id == row.kind)
                    kind = lesson.learnt;
    if (ring.guarded)
        return false;
    const great = rules.spell(spell).openFactor > 1 || rules.zonesOf(spell).any!(z => z.endSpell && rules.spell(z.endSpell).openFactor > 1);
    if (ring.full)
        return stuns(rules, spell) || !great && kind != ring.knows;
    enum worth = 2;             // ours, teeth: with fewer it would rather begin again than wait
    return !great && !stuns(rules, spell) && (ring.teeth < worth || !kind || kind == ring.knows);
}

/// Does this spell stun an enemy, at once or with the last spell of its place?
package bool stuns(const Rules rules, SpellId spell)
{
    return rules.effectsOf(spell).any!(e => e.aura == AuraKind.stun && e.targets.shape != Shape.caster)
        || rules.zonesOf(spell).any!(z => z.endSpell && rules.effectsOf(z.endSpell).any!(e => e.aura == AuraKind.stun));
}

/// Which of these moves can stun, in any form. The rows alone say that, so they are gone through once and not in every step.
package SpellId[] stunsAmong(const Rules rules, const PracticeMoveDef[] moves)
{
    SpellId[] found;
    foreach (ref row; rules.tables.spells)
        if (moves.any!(move => move.spell == row.id || move.spell == row.formOf) && stuns(rules, row.id))
            found ~= row.id;
    return found;
}

/// Straight ahead, or along whatever stands in the way. Turn is the side on which it walked around the last thing, 1 or -1.
package MoveInput towards(const World world, Vec3 at, Vec3 goal, ref int turn)
{
    enum look = 3.0f;           // ours, yards
    Vec3 way = goal - at;
    way.z = 0;
    const far = length(way);
    const heading = cast(float) atan2(way.y, way.x);
    MoveInput result = {facing: heading};
    result.buttons.add(Button.forward);
    const step = far < look ? far : look;
    foreach (i; 0 .. 7)
        foreach (side; [turn, -turn])
        {
            const angle = heading + side * i * PI / 8;
            if (!open(world, at, at + Vec3(cos(angle), sin(angle), 0) * step))
                continue;
            if (i)
                turn = side;
            result.facing = cast(float) angle;
            return result;
        }
    return result;
}

/// One of each row, by the dice. A vow it has already, or none.
package Command[] picksOf(const World world, const ref Unit unit, Random dice)
{
    Command[] picks;
    foreach (ref row; world.rules.tables.talentRows)
    {
        if (row.moment == ChoiceMoment.inCalm)
            continue;
        auto options = world.rules.tables.talents.filter!(talent => talent.row == row.id && whyNotChoose(world, unit, talent.id) == ChoiceFailure.none).array;
        if (options.length)
            picks ~= Command(unit.id, typeof(Command.action)(ChooseTalent(options[dice.below(cast(uint) options.length)].id)));
    }
    return picks;
}

/// The vow that a computer has sworn, by the dice.
TalentId anyVow(const Rules rules, ref Random dice)
{
    import engine.game.spirits : isPart;
    auto all = rules.tables.talents.filter!(talent => isVow(rules, talent.id) && !isPart(rules, talent.id)).array;
    return all.length ? all[dice.below(cast(uint) all.length)].id : TalentId.init;
}

/// It waits for the best moment of its own trap: until all is gathered, and until the time to obey is almost over.
package bool isTooSoon(const World world, const ref Unit unit, const ref Unit target, SpellId spell)
{
    import engine.game.defs : EffectKind;
    import engine.game.modifiers : shareTag;
    enum lastMs = 700;          // ours
    foreach (ref row; world.rules.effectsOf(spell))
        if (row.kind == EffectKind.spendAura)
            foreach (ref aura; target.auras)
                if (aura.caster == unit.id && shareTag(row.affects, world.rules.spell(aura.spell).tags))
                    foreach (ref effect; aura.effects)
                        if (const kind = world.rules.effect(effect.def).aura)
                        {
                            if (kind == AuraKind.gathers)
                                return aura.stacks < world.rules.spell(aura.spell).maxStacks;
                            if (kind == AuraKind.noSteps || kind == AuraKind.noUse)
                                return aura.ends - world.now > fromMs(lastMs);
                        }
    return false;
}

/// Does this take its caster somewhere else?
package bool goesSomewhere(const World world, const ref Unit unit, SpellId spell)
{
    import engine.game.defs : EffectKind;
    import engine.game.places : placeOf;
    return world.rules.spell(spell).leapsFrom || world.rules.displacement(spell) || placeOf(world, unit.id, spell)
        || world.rules.effectsOf(spell).any!(e => e.kind == EffectKind.stepBehind || e.kind == EffectKind.stepBack || e.kind == EffectKind.swapPlaces);
}

/// With two uses of a button it keeps the second until the first is back.
package bool keepsSecond(const World world, const ref Unit unit, SpellId spell)
{
    import engine.game.habits : rowOf;
    const twice = rowOf(world.rules, unit, AuraKind.twice, world.rules.spell(spell)).row;
    return twice && unit.auras.any!((ref aura) => aura.spell == twice.triggerSpell);
}

/// Has somebody forbidden it this for so long that it knows? It obeys.
package bool isForbidden(const World world, const ref Unit unit, uint reactMs, AuraKind kind)
{
    return unit.auras.any!((ref aura) => world.now - (aura.ends - aura.length) >= fromMs(reactMs) && aura.effects.any!((ref e) => world.rules.effect(e.def).aura == kind));
}

/// The buttons of other classes that the unit has borrowed.
SpellId[] borrowedBy(const Rules rules, const ref Unit unit)
{
    import engine.game.spirits : spiritOf;
    SpellId[] all;
    foreach (id; unit.talents)
        if (spiritOf(rules, id) && !rules.isPassive(rules.talent(id).spell))
            all ~= rules.talent(id).spell;
    return all;
}
