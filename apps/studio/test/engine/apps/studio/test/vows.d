/// The five vows, on the real rows. Worked out by hand.
module engine.apps.studio.test.vows;

import engine.apps.studio.test.livingweapon : order, play;
import engine.apps.studio.test.rows : even;
import engine.assets.content : Content;
import engine.core.flags : Flags;
import engine.core.math : Vec3;
import engine.core.time : fromMs, Tick, Ticks;
import engine.game.auras : addPassive, hasAura;
import engine.game.cast_ : cooldownEnds, whyNot;
import engine.game.control : Button, MoveInput;
import engine.game.defs;
import engine.game.events;
import engine.game.force : canBeForced;
import engine.game.forms : current;
import engine.game.launch : trigger;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.modifiers : damageDoneFactor, healingDoneFactor;
import engine.game.rules : Rules;
import engine.game.space : limitsOf;
import engine.game.step : ChooseTalent, Command, step, StopAttack, UseSpell;
import engine.game.talents : isVow;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any, canFind, count, filter, find, map, max;
import std.array : array;
import std.conv : text;
import std.math : isClose, PI;

private enum one = UnitId(1), two = UnitId(2);
private enum slash = SpellId(53), impale = SpellId(55), harden = SpellId(62), dash = SpellId(70);
package enum standing = SpellId(190), open_ = SpellId(191), late = SpellId(192), kept = SpellId(193), blood = SpellId(194), empty_ = SpellId(424);

package TalentId vowOf(const World w, SpellId spell)
{
    return vowOf(w.rules, spell);
}

package TalentId vowOf(const Rules rules, SpellId spell)
{
    return rules.tables.talents.find!(row => row.spell == spell)[0].id;
}

package bool has(const World w, UnitId who, SpellId spell)
{
    return w.unit(who).auras.any!(a => a.spell == spell);
}

/// As if they had come with it, for tests of somebody who is there already.
package void bind(World w, UnitId who, SpellId vow)
{
    uint last = 90_000;
    w.unit(who).talents = [vowOf(w, vow)];
    addPassive(w.rules, w.unit(who), vow, last);
}

/// Two who stand three yards apart. The first has sworn this. Without a match it is a yard, where one can swear another.
private World sworn(SpellId vow, uint class_ = 3, bool match = true, uint enemy = 4)
{
    const content = Content.named("../..", "free");
    const rules = new Rules(even(content.load!Tables, false));
    auto w = new World(rules, buildCollision(content.at.load!MapTables), match ? rules.tables.matchModes[0].id : ModeId.init, 1);
    w.spawn(ClassId(class_), 80, 0, Body(Vec3(-3, -3, 0), 0), null, vow ? [vowOf(rules, vow)] : null);
    w.spawn(ClassId(enemy), 80, 1, Body(Vec3(0, -3, 0), PI));
    return w;
}

private Command swear(const World w, SpellId vow, UnitId who = one)
{
    return order(who, ChooseTalent(vowOf(w, vow)));
}

private Command use(UnitId who, SpellId spell)
{
    return order(who, UseSpell(spell, who == one ? two : one));
}

private Schools physical()
{
    Schools schools;
    schools.add(School.physical);
    return schools;
}

private UseSpell dashes()
{
    return UseSpell(dash, UnitId.init, 1, 0, MoveInput(0, Flags!Button(Button.left), 0));
}

unittest // In a yard any class can swear any one of the five, and another takes its place at once. There is never more than one.
{
    foreach (class_; 3 .. 13)
    {
        auto w = sworn(SpellId.init, class_, false);
        assert(!w.unit(one).talents.length);
        foreach (vow; [standing, open_, late, blood, empty_, standing])
        {
            step(w, [swear(w, vow)]);
            assert(w.unit(one).talents == [vowOf(w, vow)] && !w.unit(one).planned.length, text(class_, " ", vow.value));
            assert([standing, open_, late, kept, blood, empty_].count!(spell => has(w, one, spell)) == 1 && has(w, one, vow));
        }
        assert(w.unit(one).stat(Stat.holdResist) < 50);                 // nothing of the Empty Vow is left
    }
}

unittest // In a fight the next one waits until it is over. In a match it waits for good: whoever came with one keeps it, and whoever came without has none.
{
    auto w = sworn(blood, 3, false);
    trigger(w, w.unit(two), slash, one);
    step(w, [swear(w, open_)]);
    assert(w.unit(one).inCombat && w.unit(one).talents == [vowOf(w, blood)] && w.unit(one).planned == [vowOf(w, open_)]);
    while (w.unit(one).inCombat)
        step(w, [order(one, StopAttack()), order(two, StopAttack())]);
    step(w, null);
    assert(w.unit(one).talents == [vowOf(w, open_)] && has(w, one, open_) && !has(w, one, blood));

    auto match = sworn(blood);
    step(match, [swear(match, open_), swear(match, late, two)]);
    play(match, 1300);                                                 // every row is open by now
    assert(match.unit(one).talents == [vowOf(match, blood)] && match.unit(one).planned == [vowOf(match, open_)] && has(match, one, blood));
    assert(!match.unit(two).talents.length && !has(match, two, late));
    step(match, [swear(match, blood)]);                                 // the same one again: the plan is gone
    assert(!match.unit(one).planned.length);
}

unittest // A number that is no vow gives nothing to whoever comes with it.
{
    const w = sworn(blood);
    auto other = new World(w.rules, w.map, w.mode, 1);
    foreach (id; [TalentId(24), TalentId(9999)])
        assert(!isVow(w.rules, id) && !other.unit(other.spawn(ClassId(3), 80, 0, Body(Vec3(-3, -3, 0), 0), null, [id])).talents.length);
}

unittest // Standing: 20% more of both, never a Dash, and nobody throws or pulls. Lunge still goes, a leap of its own.
{
    auto w = sworn(standing);
    assert(isClose(damageDoneFactor(w.rules, w.unit(one), physical), 1.04 * 1.2) && isClose(healingDoneFactor(w.rules, w.unit(one)), 1.04 * 1.2));
    step(w, [order(one, dashes), order(two, dashes)]);
    assert(!w.unit(one).body_.travel.remaining && w.unit(two).body_.travel.remaining > 0);
    assert(whyNot(w, w.unit(one), dash, UnitId.init, false) == CastFailure.forbidden);
    auto still = sworn(standing);
    assert(!canBeForced(still, still.unit(one), two) && canBeForced(still, still.unit(two), one));
}

unittest // Open: Harden's cooldown and the time to the next stored Shard are a quarter shorter.
{
    auto w = sworn(open_, 4);
    const ordinary = w.rules.spell(harden).cooldownMs;
    w.unit(one).powers[Power.growths].parts = 3 * powerUnit;
    step(w, [use(one, harden)]);
    assert(cooldownEnds(w, w.unit(one), w.rules.spell(harden)) - w.now == fromMs(ordinary * 3 / 4));
    const shard = w.rules.tables.spells.find!(row => row.maxUses == 3)[0];
    import engine.game.uses : spendUse;
    spendUse(w, w.unit(one), shard);
    assert(w.unit(one).uses[shard.id].next - w.now == fromMs(shard.rechargeMs * 3 / 4));
    assert(hasAura(w, w.unit(one), AuraKind.revealed) && !hasAura(w, w.unit(two), AuraKind.revealed));
}

unittest // Late, where there are no rounds: a tenth less for the first 600 steps of a fight, a quarter more until it is over, and then from the beginning.
{
    foreach (match; [false, true])
    {
        auto w = sworn(late, 3, match);
        if (match)
            (cast(MatchModeDef[]) w.rules.tables.matchModes)[0].roundsToWin = 0;
        play(w, 700);
        double factor() => damageDoneFactor(w.rules, w.unit(one), physical);
        assert(!w.rounds.number && has(w, one, late) && isClose(factor, 1.04 * 0.9));       // standing about does not count
        trigger(w, w.unit(two), slash, one);
        const began = w.unit(one).fightBegan;
        assert(began == w.now);
        while (w.now < began + Ticks(599))
        {
            if (w.now.number % 100 == 0)
                trigger(w, w.unit(two), slash, one);
            w.unit(one).health = 400_000;
            step(w, null);
        }
        assert(isClose(factor, 1.04 * 0.9) && w.unit(one).fightBegan == began);
        step(w, null);
        assert(isClose(factor, 1.04 * 1.25) && !has(w, one, late) && has(w, one, kept));
        assert(isClose(healingDoneFactor(w.rules, w.unit(one)), 1.04));
        while (w.unit(one).inCombat)
            step(w, null);
        step(w, null);
        assert(isClose(factor, 1.04 * 0.9) && has(w, one, late) && !has(w, one, kept));
    }
}

/// What lights this button up, by the rows.
private SpellId lightOf(const World w, SpellId button)
{
    foreach (ref row; w.rules.tables.effects)
        if (row.aura == AuraKind.overrides && w.rules.spell(row.spell).charges && w.rules.spell(row.triggerSpell).formOf == button)
            return row.spell;
    assert(false);
}

unittest // Blood: a lit button costs 4% of 480,000, which is 19,200, and does 1.4 times as much. Any other costs nothing and does what it always does.
{
    int blow(SpellId vow, bool lit, int health, out int left)
    {
        auto w = sworn(vow, 3, false);
        w.unit(one).powers[Power.growths].parts = 4 * powerUnit;
        if (lit)
            trigger(w, w.unit(one), lightOf(w, impale), one);
        w.unit(one).health = health;
        const hits = play(w, 120, use(one, impale), order(one, StopAttack())).filter!(hit => hit.source == one && hit.spell != SpellId.init).array;
        left = w.unit(one).health;
        assert(hits.length);
        return hits[0].amount + hits[0].absorbed;
    }
    int left;
    const lit = blow(SpellId.init, true, 480_000, left), plain = blow(SpellId.init, false, 480_000, left);
    assert(left == 480_000);
    const more = blow(blood, true, 480_000, left);
    assert(left == 480_000 - 19_200, text(left));
    assert(more >= cast(int)(lit * 1.4) - 1 && more <= cast(int)(lit * 1.4) + 1, text(lit, " ", more));
    assert(blow(blood, false, 480_000, left) == plain && left == 480_000);
    blow(blood, true, 500, left);
    assert(left == 1);                                                  // never the life
}

unittest // Blood: what a lit button leaves on the ground, what it opens and what it holds off is 40% more too. One that only blinds has nothing to give back, and costs nothing.
{
    enum wave = SpellId(152), meteor = SpellId(250), guard = SpellId(133), flash = SpellId(125);
    // the largest amount that somebody took from it, or the shield, and what was paid
    int most(SpellId vow, uint class_, SpellId button, out int paid)
    {
        auto w = sworn(vow, class_);
        foreach (ref pool; w.unit(one).powers)
            pool.parts = 0;
        trigger(w, w.unit(one), lightOf(w, button), one);
        const before = w.unit(one).health;
        const hits = play(w, 100, use(one, button), order(one, StopAttack())).filter!(hit => hit.source == one && hit.spell).array;
        paid = before - w.unit(one).health;
        int all;
        foreach (hit; hits)
            all = max(all, hit.amount + hit.absorbed);
        foreach (ref aura; w.unit(one).auras)
            foreach (ref effect; aura.effects)
                if (w.rules.effect(effect.def).aura == AuraKind.absorb)
                    all = max(all, cast(int) effect.amount);
        return all;
    }
    foreach (row; [[10, wave.value], [10, meteor.value], [8, guard.value]])
    {
        int without, with_;
        const plain = most(SpellId.init, row[0], SpellId(row[1]), without), more = most(blood, row[0], SpellId(row[1]), with_);
        assert(plain && !without && more >= cast(int)(plain * 1.4) - 1 && more <= cast(int)(plain * 1.4) + 1, text(row, " ", plain, " ", more));
        assert(with_ > 0, text(row));
    }
    int paid;
    assert(!most(blood, 5, flash, paid) && !paid);
}

unittest // Empty: nor what a talent makes of the ultimate, which is the same button.
{
    uint forms;
    foreach (class_; 3 .. 13)
    {
        auto w = sworn(empty_, class_);
        foreach (ref row; w.rules.tables.spells)
        {
            if (!row.formOf || !w.rules.spell(row.formOf).tags.canFind(w.rules.effectsOf(empty_).find!(e => e.aura == AuraKind.forbids)[0].affects[0])
                || !w.rules.tables.classSpells.any!(known => known.class_ == ClassId(class_) && known.spell == row.formOf))
                continue;
            // whatever turns the button into this
            foreach (ref effect; w.rules.tables.effects)
                if (effect.aura == AuraKind.overrides && effect.triggerSpell == row.id && !w.unit(one).auras.any!(a => a.spell == effect.spell))
                {
                    auto own = sworn(empty_, class_);
                    uint last = 95_000;
                    addPassive(own.rules, own.unit(one), effect.spell, last);
                    foreach (ref pool; own.unit(one).powers)
                        pool.parts = 100 * powerUnit;
                    if (current(own, own.unit(one), row.formOf) != row.id)
                        continue;
                    assert(whyNot(own, own.unit(one), row.id, two, false) == CastFailure.forbidden, text(class_, " ", row.id.value));
                    forms++;
                }
        }
    }
    assert(forms >= 5, text(forms));
}

unittest // Empty: no class can use its ultimate, but everything else. It runs 15 points faster beside what its class has, and what holds it lasts half as long.
{
    uint ultimates;
    foreach (class_; 3 .. 13)
    {
        auto w = sworn(empty_, class_);
        foreach (ref row; w.rules.tables.classSpells)
        {
            if (row.class_ != ClassId(class_) || w.rules.isPassive(row.spell))
                continue;
            const isUltimate = w.rules.effectsOf(empty_).any!(e => e.aura == AuraKind.forbids && e.affects.any!(t => w.rules.spell(row.spell).tags.canFind(t)));
            ultimates += isUltimate;
            foreach (ref pool; w.unit(one).powers)
                pool.parts = 100 * powerUnit;
            assert((whyNot(w, w.unit(one), row.spell, two, false) == CastFailure.forbidden) == isUltimate, text(class_, " ", row.spell.value));
        }
    }
    assert(ultimates == 10);

    auto w = sworn(empty_), plain = sworn(SpellId.init);
    assert(isClose(limitsOf(w, w.unit(one)).forward, limitsOf(plain, plain.unit(one)).forward + 0.15, 1e-4));
    assert(w.unit(one).stat(Stat.holdResist) == plain.unit(one).stat(Stat.holdResist) + 50);
}
