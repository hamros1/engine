/// Rounds, the break before each and what is dealt in it, on the real rows: 2 rounds win, 15 s are 900 steps, and three of the four vows are on offer.
module engine.apps.studio.test.rounds;

import engine.apps.studio.test.livingweapon : order, use;
import engine.apps.studio.test.practice : drill;
import engine.apps.studio.test.vows : vowOf;
import engine.assets.content : Content;
import engine.core.flags : Flags;
import engine.core.math : Vec3;
import engine.core.random : Random;
import engine.core.time : Tick, Ticks;
import engine.game.auras : hasAura;
import engine.game.cast_ : cooldownEnds;
import engine.game.control : Button, MoveInput;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.modifiers : damageDoneFactor, healingDoneFactor;
import engine.game.rounds : isBreak, isBroughtBack;
import engine.game.rules : Rules;
import engine.game.step;
import engine.game.talents : ChoiceFailure, onOffer, opensAt, whyNotChoose;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : all, any, canFind, equal;
import std.conv : text;
import std.math : isClose, PI;
import std.sumtype : match;

private enum one = UnitId(1), two = UnitId(2);
private enum melee = ClassId(3), caster = ClassId(4), narai = ClassId(13);
private enum vows = TalentRowId(4);
private enum uint slash = 53;
private enum harden = SpellId(62), dash = SpellId(70);
private enum rooted = SpellId(190), open_ = SpellId(191), late = SpellId(192), kept = SpellId(193), blood = SpellId(194);

/// The rows as they are, only without the few percent by which hits differ.
package World arena(ulong seed = 1, ClassId first = melee, ClassId second = caster)
{
    const content = Content.named("../..", "free");
    auto tables = content.load!Tables;
    tables.combatRules[0].hitSpread = 0;
    const rules = new Rules(tables);
    auto w = new World(rules, buildCollision(content.at.load!MapTables), rules.tables.matchModes[0].id, seed);
    w.spawn(first, 80, 0, Body(Vec3(-3, -3, 0), 0));
    w.spawn(second, 80, 1, Body(Vec3(0, -3, 0), PI));
    return w;
}

package void run(World w, int steps, const Command[] commands...)
{
    foreach (i; 0 .. steps)
        step(w, i ? null : commands);
}

/// To the last step of the break.
package void await(World w, const Command[] commands...)
{
    step(w, commands);
    while (w.now < w.rounds.begins)
        step(w, null);
}

/// To the end of the pause and one step further, which brings everybody back.
package void comeBack(World w)
{
    do
        step(w, null);
    while (!isBroughtBack(w));
}

/// One dies in this step.
package void fall(World w, UnitId[] those...)
{
    foreach (who; those)
    {
        w.unit(who).health = 0;
        w.unit(who).alive = false;
    }
    step(w, null);
}

private bool has(const World w, UnitId who, SpellId spell) => w.unit(who).auras.any!(a => a.spell == spell);
private Command swear(const World w, UnitId who, SpellId vow) => order(who, ChooseTalent(vowOf(w, vow)));
private Command walk(UnitId who) => order(who, Move(Vec3(1, 0, 0), 1));

private Schools physical()
{
    Schools schools;
    schools.add(School.physical);
    return schools;
}

unittest // Steps 1 to 900 are the break: nobody walks, turns, strikes or is hurt, and in step 901 they do. The talents open 0, 20 and 40 s after that.
{
    auto w = arena;
    foreach (i; 1 .. 901)
    {
        step(w, [walk(two), use(one, slash), order(one, StopAttack())]);
        assert(isBreak(w) && w.now == Tick(i) && w.rounds.number == 1 && w.rounds.begins == Tick(900) && !isBroughtBack(w));
        assert(w.unit(two).body_.position == Vec3(0, -3, 0) && w.unit(two).body_.facing == float(PI) && !w.events.length && !w.unit(one).hasFought);
    }
    const health = w.unit(two).health;
    step(w, [walk(two), use(one, slash), order(one, StopAttack())]);
    assert(!isBreak(w) && w.unit(two).body_.position.x > 0 && w.unit(two).health == health - 9360);
    foreach (i, opens; [900, 900 + 1200, 900 + 2400])
        assert(opensAt(w, w.rules.tables.talentRows[i].id) == Tick(opens));
}

unittest // An ordinary talent chosen in the break is a plan that can change, and is in force when the round begins.
{
    auto w = arena;
    step(w, [order(one, ChooseTalent(TalentId(23)))]);
    assert(w.unit(one).planned == [TalentId(23)] && !w.unit(one).talents.length);
    await(w, order(one, ChooseTalent(TalentId(24))));
    assert(w.unit(one).planned == [TalentId(24)] && !w.unit(one).talents.length);
    step(w, null);
    assert(w.unit(one).talents == [TalentId(24)] && !w.unit(one).planned.length);
}

unittest // Whoever wins a round gets it, and after 2 s and 15 s, 1,020 steps, the next one begins with everybody as at the start. Two rounds are the match.
{
    auto w = arena;
    const fresh = w.unit(one).health, theirs = w.unit(two).health;
    await(w, order(one, ChooseTalent(TalentId(23))));
    const auras = w.unit(one).auras.length;
    run(w, 100, use(one, slash), walk(two));
    // everything that a fight leaves behind
    trigger(w, w.unit(two), SpellId(54), one);
    w.unit(one).cooldowns ~= Cooldown(harden, w.now + Ticks(9000));
    w.unit(one).lockedUntil[] = w.now + Ticks(9000);
    w.unit(one).powers[Power.strain].parts = 80 * powerUnit;
    w.unit(one).powers[Power.growths].parts = 0;
    w.unit(one).health = 1000;
    w.unit(one).body_.position = Vec3(-9, -3, 0);
    assert(w.unit(one).hasFought && w.unit(two).hasFought && w.unit(one).inCombat);
    const ends = w.now + Ticks(1);
    fall(w, two);
    assert(!w.ended && w.rounds.won == [1] && w.rounds.number == 2 && w.rounds.begins == ends + Ticks(1020));
    assert(!w.unit(two).alive && w.unit(one).health < fresh && isBreak(w) && !isBroughtBack(w));       // everybody saw it
    comeBack(w);
    assert(w.now == ends + Ticks(121) && w.unit(two).alive && w.unit(one).health == fresh && w.unit(two).health == theirs);
    foreach (who; [one, two])
    {
        const unit = &w.unit(who);
        assert(unit.body_.position == Vec3(who == one ? -3 : 0, -3, 0) && unit.body_.facing == (who == one ? 0 : float(PI)));
        assert(!unit.cooldowns.length && !unit.uses.length && !unit.hasFought && !unit.inCombat && !unit.isCasting && unit.lockedUntil[].all!(t => t <= w.now));
        assert(unit.powers[Power.strain].whole == 50 && unit.powers[Power.growths].whole == 4 && unit.globalCooldownEnds <= w.now);
    }
    assert(!has(w, one, SpellId(54)) && !w.zones.length && !w.projectiles.length);
    assert(w.unit(one).talents == [TalentId(23)] && w.unit(one).auras.length == auras);         // the bleeding is gone, and that talent is a button
    step(w, null);
    assert(!isBroughtBack(w));
    await(w);
    assert(w.now == ends + Ticks(1020));
    step(w, [use(one, slash), order(one, StopAttack())]);
    assert(w.unit(two).health == theirs - 9360);
    fall(w, one);
    assert(w.rounds.won == [1, 1] && w.rounds.number == 3 && !w.ended);
    await(w);
    step(w, null);
    fall(w, one);
    assert(w.ended && w.rounds.won == [1, 2] && w.rounds.number == 3);
    assert(w.events.any!(event => event.match!((const MatchEnded end) => end.winner == 1 && !end.draw, (const _) => false)));
}

unittest // Both fall in one step: nobody has won, the same round is played again, and nobody gets a second card for it.
{
    auto w = arena;
    step(w, null);
    const card = onOffer(w, w.unit(one), vows)[0];
    await(w, order(one, ChooseTalent(card)));
    step(w, null);
    assert(w.unit(one).talents == [card] && !w.unit(two).talents.length);
    fall(w, one, two);
    assert(!w.ended && w.rounds.number == 1 && !w.rounds.won.length && isBreak(w));
    comeBack(w);
    assert(w.unit(one).alive && w.unit(two).alive && !onOffer(w, w.unit(one), vows).length && !onOffer(w, w.unit(two), vows).length);
    await(w);
    step(w, null);
    assert(!isBreak(w) && w.unit(one).talents == [card]);
}

unittest // The 25 minutes, 90,000 steps, run on. In a break or in a round: when they are over whoever is ahead has won.
{
    foreach (between; [false, true])
    {
        auto w = arena;
        await(w);
        step(w, null);
        fall(w, two);
        comeBack(w);
        w.now = Tick(89_990);
        w.rounds.begins = Tick(between ? 90_300 : 89_800);
        while (w.now.number < 89_999)
            step(w, null);
        assert(!w.ended && isBreak(w) == between);
        step(w, null);
        assert(w.ended && w.rounds.won == [1]);
        assert(w.events.any!(event => event.match!((const MatchEnded end) => !end.draw && end.winner == 0, (const _) => false)));
    }
}

unittest // The same three for both, never one that somebody has: 3 of 4, then 3 that are left, then 2. Every vow comes, and each hit stays what it was.
{
    bool[uint] seen;
    foreach (seed; 1 .. 40)
    {
        auto w = arena(seed);
        step(w, null);
        TalentId[] mine() => onOffer(w, w.unit(one), vows);
        const first = mine;
        assert(first.length == 3 && w.unit(two).offered == first && first[0] != first[1] && first[1] != first[2] && first[0] != first[2]);
        foreach (id; first)
            seen[id.value] = true;
        foreach (id; [13, 14, 15, 16])
            assert((whyNotChoose(w, w.unit(one), TalentId(id)) == ChoiceFailure.none) == first.canFind(TalentId(id)));
        await(w, order(one, ChooseTalent(first[0])));
        assert(w.random == Random(seed));
        step(w, null);
        assert(!mine.length && whyNotChoose(w, w.unit(two), first[0]) == ChoiceFailure.closed);
        fall(w, two);
        comeBack(w);
        const second = mine;
        assert(second.length == 3 && !second.canFind(first[0]) && w.unit(two).offered.length == 3);
        // who has nothing yet is dealt in the same order
        TalentId[] shared_;
        foreach (id; w.unit(two).offered)
            if (id != first[0])
                shared_ ~= id;
        assert(equal(shared_, second[0 .. shared_.length]));
        await(w, order(one, ChooseTalent(second[2])));
        step(w, null);
        assert(w.unit(one).talents == [first[0], second[2]]);
        fall(w, one);
        comeBack(w);
        assert(mine.length == 2 && w.unit(two).offered.length == 3);
        await(w, order(one, ChooseTalent(mine[1])));
        step(w, null);
        assert(w.unit(one).talents.length == 3 && !w.unit(two).talents.length);     // no choice is none
        auto again = arena(seed);
        step(again, null);
        assert(again.unit(one).offered == first);
    }
    assert(seen.length == 4);
}

unittest // The card changes until step 900. What is not on offer is refused, and so is everything once the round has begun.
{
    auto w = arena;
    step(w, null);
    const cards = w.unit(one).offered;
    TalentId missing;
    foreach (id; [13, 14, 15, 16])
        if (!cards.canFind(TalentId(id)))
            missing = TalentId(id);
    step(w, [order(one, ChooseTalent(cards[0]))]);
    step(w, [order(one, ChooseTalent(missing))]);
    assert(w.unit(one).planned == [cards[0]]);
    while (w.now.number < 899)
        step(w, null);
    step(w, [order(one, ChooseTalent(cards[1]))]);
    assert(isBreak(w) && w.unit(one).planned == [cards[1]] && !w.unit(one).talents.length);
    step(w, [order(one, ChooseTalent(cards[2])), order(two, ChooseTalent(cards[2]))]);
    assert(w.unit(one).talents == [cards[1]] && !w.unit(one).planned.length && !w.unit(two).talents.length && !w.unit(two).planned.length);
}

/// These are sworn already, as if in the rounds before, and a new round begins.
private World sworn(SpellId[] those...)
{
    auto w = arena;
    await(w);
    foreach (vow; those)
        w.unit(one).talents ~= vowOf(w, vow);
    fall(w, two);
    await(w);
    step(w, null);
    return w;
}

unittest // The Late Vow counts 1800 steps in each round: 10% less, then 15% more, and in the next round 10% less again.
{
    auto w = sworn(late);
    foreach (round; 0 .. 2)
    {
        const begins = w.rounds.begins;
        while (w.now < begins + Ticks(1799))
            step(w, null);
        assert(has(w, one, late) && !has(w, one, kept) && isClose(damageDoneFactor(w.rules, w.unit(one), physical), 1.04 * 0.9));
        step(w, null);
        assert(!has(w, one, late) && has(w, one, kept) && isClose(damageDoneFactor(w.rules, w.unit(one), physical), 1.04 * 1.15));
        if (!round)
            fall(w, one);
        await(w);
        step(w, null);
    }
}

unittest // Rooted, Late and Open together. 9,000 x 1.04 x 1.15 x 0.9 is 9,687.6, and after 30 s x 1.15 instead 12,378.6. Healing knows only Rooted.
{
    auto w = sworn(rooted, late, open_);
    const ordinary = w.rules.spell(harden).cooldownMs;
    const whole = w.unit(two).health;
    step(w, [use(one, slash), order(one, StopAttack())]);
    assert(w.unit(two).health == whole - 9687, text(whole - w.unit(two).health));
    assert(isClose(healingDoneFactor(w.rules, w.unit(one)), 1.04 * 1.15));
    while (w.now <= w.rounds.begins + Ticks(1800))
        step(w, null);
    const before = w.unit(two).health;
    step(w, [use(one, slash), order(one, StopAttack())]);
    assert(w.unit(two).health == before - 12_378, text(before - w.unit(two).health));
    run(w, 100);
    step(w, [order(one, UseSpell(harden))]);
    assert(cooldownEnds(w.unit(one), w.rules.spell(harden)) - w.now == Ticks(ordinary * 9 / 10 * 60 / 1000) && hasAura(w, w.unit(one), AuraKind.revealed));
    step(w, [order(one, UseSpell(dash, UnitId.init, 1, 0, MoveInput(0, Flags!Button(Button.left), 0)))]);
    assert(!w.unit(one).body_.travel.remaining);
}

unittest // Blood beside Open: Harden costs 2% of 480,000 once and is ready a tenth sooner. Blood beside Rooted: Strain 24% faster, and 15% more damage.
{
    auto w = sworn(blood, open_);
    assert(w.unit(one).stat(Stat.powerBonus) == 24);
    step(w, [order(one, UseSpell(harden))]);
    assert(w.unit(one).health == 480_000 - 9600);
    assert(cooldownEnds(w.unit(one), w.rules.spell(harden)) - w.now == Ticks(w.rules.spell(harden).cooldownMs * 9 / 10 * 60 / 1000));
    w = sworn(blood, rooted);
    assert(w.unit(one).stat(Stat.powerBonus) == 24 && isClose(damageDoneFactor(w.rules, w.unit(one), physical), 1.04 * 1.15));
}

unittest // Healing gets weaker from 90 s of each round on, step 5400, and is whole again in the next.
{
    auto w = arena;
    const dampened = w.rules.tables.dampening[0].spell;
    foreach (round; 0 .. 2)
    {
        await(w);
        while (w.now < w.rounds.begins + Ticks(5399))
            step(w, null);
        assert(!has(w, one, dampened));
        step(w, null);
        assert(has(w, one, dampened) && has(w, two, dampened));
        fall(w, two);
        if (!round)
            comeBack(w);
        assert(round || !has(w, one, dampened));
    }
}

unittest // A fight against a creature is one fight, with no break and the whole row of vows, as before.
{
    auto w = arena(1, melee, narai);
    step(w, [walk(one)]);
    assert(!w.rounds.number && !isBreak(w) && w.unit(one).body_.position.x > -3 && onOffer(w, w.unit(one), vows).length == 4);
    step(w, [swear(w, one, blood)]);
    assert(has(w, one, blood) && !onOffer(w, w.unit(one), vows).length);
    fall(w, two);
    assert(w.ended);
}

unittest // Two computers play it to its end. Each takes at most one vow for a round, only from what it was dealt, and sometimes none.
{
    size_t none, some;
    foreach (seed; 1 .. 7)
    {
        auto w = arena(seed, ClassId(3), ClassId(5));
        auto left = drill(w, seed, one), right = drill(w, seed + 50);
        size_t most;
        while (!w.ended)
        {
            const breaks = isBreak(w), round = w.rounds.number;
            step(w, left.think(w, one, two).dup ~ right.think(w, two, one));
            if (!breaks || round != w.rounds.number)
                continue;
            foreach (ref unit; w.units)
                foreach (id; unit.planned)
                    assert(w.rules.talent(id).row != vows || unit.offered.canFind(id));
        }
        foreach (ref unit; w.units)
        {
            size_t sworn_;
            foreach (id; unit.talents)
                sworn_ += w.rules.talent(id).row == vows;
            assert(sworn_ <= w.rounds.number, text(seed));
            some += sworn_;
            none += w.rounds.number - sworn_;
        }
        assert(w.rounds.won.any!(won => won == 2) && w.rounds.number <= 3, text(seed, " ", w.rounds));
    }
    assert(none && some > none, text(none, " ", some));
}

unittest // Rounds need a last side to win them and a break, and what is dealt is dealt for a round and does not open later.
{
    import engine.game.rules : RulesException;
    import std.exception : assertThrown;

    void refused(scope void delegate(ref Tables) spoil)
    {
        auto tables = Content.named("../..", "free").load!Tables;
        new Rules(tables);
        spoil(tables);
        assertThrown!RulesException(new Rules(tables));
    }
    refused((ref tables) { tables.matchModes[0].breakMs = 0; });
    refused((ref tables) { tables.matchModes[0].breakMs = 70_000; });
    refused((ref tables) { tables.matchModes[0].roundsToWin = 0; });
    refused((ref tables) { tables.matchModes[0].roundsToWin = 0; tables.matchModes[0].breakMs = 0; });     // the pause is left
    refused((ref tables) { tables.matchModes[0].ends = MatchEnd.goals; });
    refused((ref tables) { tables.talentRows[3].offers = 0; });
    refused((ref tables) { tables.talentRows[3].moment = ChoiceMoment.once; });
    refused((ref tables) { tables.talentRows[3].opensMs = 1000; });
}
