/// One technique of your own for each spec, on the real rows: Second Star, Domain without Walls, Vector, Puppet Strings and In Their Place. Worked out by hand.
module engine.apps.studio.test.techniques;

import engine.apps.studio.test.given : given, has;
import engine.apps.studio.test.livingweapon : order, play, use;
import engine.apps.studio.test.rounds : await, comeBack, fall;
import engine.apps.studio.test.rows : even;
import engine.assets.content : Content;
import engine.core.math : length, Vec3;
import engine.game.auras : hasAura;
import engine.game.cast_ : cooldownEnds, whyNot;
import engine.game.defs;
import engine.game.events;
import engine.game.forms : current;
import engine.game.hit : isOpen;
import engine.game.launch : trigger;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.powers : gain;
import engine.game.rules : Rules;
import engine.game.step : Move, step, StopAttack, UseSpell;
import engine.game.talents : isPlain, isVow, keeping;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : count, filter;
import std.array : array;
import std.conv : text;
import std.math : abs, PI;

private enum melee = ClassId(3), hacker = ClassId(7), hexer = ClassId(9), mind = ClassId(10), healer = ClassId(11), support = ClassId(12);
private enum one = UnitId(1), two = UnitId(2), three = UnitId(3);
private enum star = SpellId(446), strings = SpellId(431), wallless = SpellId(434), theirPlace = SpellId(438), vector = SpellId(440);
private enum meteor = SpellId(250), fall_ = SpellId(251), virus = SpellId(117), puppet = SpellId(280), led = SpellId(433), domain = SpellId(145),
    cut = SpellId(437), hex = SpellId(139), slash = SpellId(53), shield = SpellId(164), return_ = SpellId(162), raise = SpellId(439);

private World apart(World w, float yards)
{
    w.unit(one).body_.position = Vec3(-5, -3, 0);
    w.unit(two).body_.position = Vec3(-5 + yards, -3, 0);
    return w;
}

unittest // Second Star: 81,000 as every Meteor with five pieces, and the same again 60 steps later. Whoever leaves between the two takes one.
{
    foreach (leaves; [false, true])
    {
        auto w = apart(given(mind, [star], melee), 10);
        assert(current(w, w.unit(one), meteor) == SpellId(447) && w.unit(one).powers[Power.rubble].whole == 5);
        assert(!play(w, 62, use(one, meteor.value)).length && w.zones.length == 2 && !w.unit(one).powers[Power.rubble].whole);
        uint first, second, at;
        int[] amounts;
        foreach (i; 0 .. 180)
            foreach (ref hit; play(w, 1))
            {
                assert(hit.spell == fall_);
                amounts ~= hit.amount;
                if (first)
                    second = i;
                else
                {
                    first = i;
                    if (leaves)
                        w.unit(two).body_.position.x += 7;
                }
            }
        assert(amounts == (leaves ? [81_000] : [81_000, 81_000]) && (leaves || second - first == 60), text(amounts, first, " ", second));
    }
}

unittest // The lit Meteor falls twice too, and without the technique it is what it was.
{
    foreach (chosen; [false, true])
    {
        auto w = apart(given(mind, chosen ? [star] : null, melee), 10);
        trigger(w, w.unit(one), SpellId(373), one);
        assert(current(w, w.unit(one), meteor) == SpellId(chosen ? 430 : 374), text(current(w, w.unit(one), meteor)));
        play(w, 2, use(one, meteor.value));
        assert(w.zones.length == (chosen ? 2 : 1));
    }
}

unittest // Domain without Walls: 5,000 and 4% with a Force of 6 every second to 24 yards, and nothing beyond. One aims in and out.
{
    foreach (sure; [false, true])
    {
        auto w = apart(given(hexer, sure ? [SpellId(292), wallless] : [wallless], melee), 20);
        assert(current(w, w.unit(one), domain) == SpellId(sure ? 436 : 435));
        gain(w, w.unit(one), Power.spite, 100);
        while (!w.zones.length)
            play(w, 1, w.unit(one).isCasting ? null : [use(one, domain.value)]);
        const hits = play(w, 121).filter!(hit => hit.spell == cut).array;
        assert(hits.length >= 2 && hits.length <= 3 && hits[0].amount == 5200, text(hits));
        w.unit(one).globalCooldownEnds = w.now;
        assert(whyNot(w, w.unit(one), hex, two, false) == CastFailure.none);
        w.unit(two).body_.position.x = w.zones[0].at.x + 24.5f;
        assert(whyNot(w, w.unit(one), hex, two, false) == CastFailure.none && !play(w, 121).count!(hit => hit.spell == cut));
    }
}

unittest // Vector: a Slash of 9,360 goes back whole and takes nothing off the 18,000. The next one does.
{
    auto w = given(support, [vector], melee);
    play(w, 2, order(one, UseSpell(shield, one)));
    assert(has(w, one, SpellId(441)) && has(w, one, SpellId(442)));
    double left()
    {
        foreach (ref aura; w.unit(one).auras)
            foreach (ref effect; aura.effects)
                if (w.rules.effect(effect.def).aura == AuraKind.absorb)
                    return effect.amount;
        return 0;
    }
    const mine = w.unit(one).health, theirs = w.unit(two).health, whole = left;
    play(w, 1, use(two, slash.value), order(two, StopAttack()));
    assert(w.unit(one).health == mine && left == whole && w.unit(two).health == theirs - 9360 && !has(w, one, SpellId(442)), text(theirs - w.unit(two).health, " ", left));
    play(w, 80);
    play(w, 1, use(two, slash.value), order(two, StopAttack()));
    assert(w.unit(one).health == mine && left == whole - 9360 && w.unit(two).health == theirs - 9360);
    assert(whole >= 17_000 && whole <= 20_000, text(whole));
}

unittest // Puppet Strings: they go as far as their leader goes, and nowhere by themselves. They are open and not stunned, and it ends like a Puppet.
{
    auto w = apart(given(hacker, [strings], melee), 15);
    play(w, 61, use(one, virus.value));
    play(w, 50, use(one, puppet.value));
    assert(has(w, two, led) && !has(w, two, virus) && isOpen(w, w.unit(two)) && !hasAura(w, w.unit(two), AuraKind.stun));
    assert(whyNot(w, w.unit(two), SpellId(62), two, false) != CastFailure.stunned);
    const from = w.unit(two).body_.position;
    play(w, 30, order(two, Move(Vec3(1, 0, 0), 0)));
    assert(length(w.unit(two).body_.position - from) < 0.01f);              // their legs do not obey them
    const mine = w.unit(one).body_.position;
    play(w, 60, order(one, Move(Vec3(0, 1, 0), 0)));
    const gone = w.unit(one).body_.position.y - mine.y, led_ = w.unit(two).body_.position.y - from.y;
    assert(gone > 5 && abs(gone - led_) < 1.4f, text(gone, " ", led_));     // up to one path of nine steps behind
    const aside = w.unit(one).body_.position.x - mine.x, ledAside = w.unit(two).body_.position.x - from.x;
    assert(abs(aside - ledAside) < 0.3f, text(aside, " ", ledAside));      // the leader slides along a pillar, and so do they
    play(w, 160, order(one, Move(Vec3(0, 0, 0), 0)));
    assert(!has(w, two, led) && !isOpen(w, w.unit(two)));
}

unittest // What ends a stun ends it, and whoever swore the Standing Vow is not led.
{
    auto w = apart(given(hacker, [strings], melee), 15);
    play(w, 61, use(one, virus.value));
    play(w, 50, use(one, puppet.value));
    assert(has(w, two, led));
    w.unit(two).powers[Power.strain].parts = 100 * powerUnit;
    w.unit(two).globalCooldownEnds = w.now;
    assert(whyNot(w, w.unit(two), SpellId(93), two, false) == CastFailure.none, text(whyNot(w, w.unit(two), SpellId(93), two, false)));
    play(w, 2, use(two, 93));
    assert(!has(w, two, led), text(w.unit(two).auras));
}

/// A healer who has the technique, a friend, and an enemy.
private World team(const SpellId[] his, bool rounds = false)
{
    const content = Content.named("../..", "free");
    auto tables = content.load!Tables;
    tables.combatRules[0].hitSpread = 0;
    const rules = new Rules(rounds ? tables : even(tables));
    auto w = new World(rules, buildCollision(content.at.load!MapTables), rules.tables.matchModes[0].id, 3);
    w.spawn(healer, 80, 0, Body(Vec3(-5, -3, 0), 0), his);
    w.spawn(melee, 80, 0, Body(Vec3(-2, -3, 0), 0));
    w.spawn(melee, 80, 1, Body(Vec3(12, -3, 0), PI));
    return w;
}

private void kill(World w, UnitId who)
{
    foreach (_; 0 .. 40)
        if (w.unit(who).alive)
        {
            w.unit(who).health = 1;
            trigger(w, w.unit(three), slash, who);
        }
    assert(!w.unit(who).alive);
}

unittest // In Their Place: only on somebody who has fallen. They have 40% where they lay, 192,000 of 480,000, and the healer a tenth of their own.
{
    auto w = team([theirPlace]);
    gain(w, w.unit(one), Power.spite, 100);
    assert(current(w, w.unit(one), return_) == raise && whyNot(w, w.unit(one), raise, two, false) == CastFailure.badTarget);
    kill(w, two);
    const lay = w.unit(two).body_.position;
    assert(whyNot(w, w.unit(one), raise, two, false) == CastFailure.none, text(whyNot(w, w.unit(one), raise, two, false)));
    play(w, 1, order(one, UseSpell(return_, two)));
    assert(w.unit(one).isCasting);
    while (w.unit(one).isCasting)
        play(w, 1);
    assert(w.unit(two).alive && w.risen == [two] && w.unit(two).health == 192_000 && w.unit(two).body_.position == lay, text(w.unit(two).health));
    const most = cast(int) w.unit(one).stat(Stat.maxHealth);
    assert(w.unit(one).health == most / 10, text(w.unit(one).health, " of ", most));
    play(w, 1);
    assert(!w.risen.length && w.unit(two).alive);
    assert((cooldownEnds(w, w.unit(one), w.rules.spell(raise)) - w.now).count > 35_000);          // ten minutes
    play(w, 60, use(two, slash.value));                                    // they fight on
    assert(w.unit(two).alive);
}

unittest // Without the technique nobody dead can be helped. An enemy who has fallen stays where they are.
{
    auto w = team(null);
    gain(w, w.unit(one), Power.spite, 100);
    kill(w, two);
    assert(whyNot(w, w.unit(one), return_, two, false) == CastFailure.targetDead);
    w = team([theirPlace]);
    gain(w, w.unit(one), Power.spite, 100);
    w.unit(three).health = 0;
    w.unit(three).alive = false;
    assert(whyNot(w, w.unit(one), raise, three, false) != CastFailure.none);
}

unittest // Once in a round, and in the next one again.
{
    auto w = team([theirPlace], true);
    await(w);
    step(w, null);
    gain(w, w.unit(one), Power.spite, 100);
    kill(w, two);
    play(w, 90, order(one, UseSpell(return_, two)));
    assert(w.unit(two).alive && w.rounds.number == 1);
    gain(w, w.unit(one), Power.spite, 100);
    kill(w, two);
    play(w, 60);
    assert(whyNot(w, w.unit(one), raise, two, false) == CastFailure.cooldown);
    fall(w, one, two);
    comeBack(w);
    assert(w.unit(one).alive && w.unit(two).alive && !w.unit(one).cooldowns.length);
}

unittest // One of each row for each spec. A vow does not push a technique out, and a technique of another spec stays.
{
    auto w = given(mind, null, melee);
    const rules = w.rules;
    TalentId of(ClassId class_, SpellId spell)
    {
        foreach (ref talent; rules.tables.talents)
            if (talent.class_ == class_ && talent.spell == spell)
                return talent.id;
        assert(0);
    }
    const plain = of(mind, SpellId(445)), second = of(mind, star), other = of(hacker, strings);
    TalentId vow;
    foreach (ref talent; rules.tables.talents)
        if (isVow(rules, talent.id))
            vow = talent.id;
    assert(isPlain(rules, plain) && !isPlain(rules, second) && !isPlain(rules, vow) && !isVow(rules, second));
    const all = keeping(rules, keeping(rules, keeping(rules, null, second), vow), other);
    assert(all.length == 3 && keeping(rules, all, second) == all);
    const back = keeping(rules, all, plain);
    assert(back.length == 3 && back.count(second) == 0 && back.count(plain) == 1 && back.count(other) == 1);

    // a new unit takes what is for its spec
    const who = w.spawn(mind, 80, 0, Body(Vec3(-8, -3, 0), 0), null, all);
    assert(w.unit(who).talents.length == 2 && has(w, who, star) && !has(w, who, strings));
}

unittest // Whoever is raised late heals no better than the others: at 100 s and a bit three times 4%, also if they lay dead since 80 s.
{
    auto w = team([theirPlace]);
    ubyte worn(UnitId who)
    {
        foreach (ref aura; w.unit(who).auras)
            if (aura.spell == w.rules.tables.dampening[0].spell)
                return aura.stacks;
        return 0;
    }
    play(w, 80 * 60);
    kill(w, two);
    play(w, 20 * 60 + 30);
    assert(worn(one) == 3 && !worn(two), text(worn(one)));
    gain(w, w.unit(one), Power.spite, 100);
    play(w, 90, order(one, UseSpell(return_, two)));
    assert(w.unit(two).alive && worn(two) == 3, text(worn(two)));
    play(w, 5 * 60);
    assert(worn(one) == 4 && worn(two) == 4);
}

unittest // Whoever leads a puppet against a wall and stands there leads nobody on.
{
    auto w = apart(given(hacker, [strings], melee), 15);
    play(w, 61, use(one, virus.value));
    play(w, 50, use(one, puppet.value));
    assert(has(w, two, led));
    w.unit(one).body_.position = Vec3(20.5f, -3, 0);
    Vec3 mine;
    foreach (i; 0 .. 60)
    {
        mine = w.unit(one).body_.position;
        play(w, 1, order(one, Move(Vec3(1, 0, 0), 0)));
    }
    assert(length(w.unit(one).body_.position - mine) < 0.01f, text(w.unit(one).body_.position));
    const from = w.unit(two).body_.position;
    play(w, 30, order(one, Move(Vec3(1, 0, 0), 0)));
    assert(has(w, two, led) && length(w.unit(two).body_.position - from) < 0.01f, text(w.unit(two).body_.position - from));
}

unittest // A Lunge at somebody with Vector: the hold does not come back, and whoever leapt walks as soon as they land.
{
    auto w = apart(given(support, [vector], melee), 8);
    play(w, 2, order(one, UseSpell(shield, one)));
    play(w, 45, use(two, 68));
    assert(!w.unit(two).body_.travel.remaining && !hasAura(w, w.unit(two), AuraKind.hold));
    const from = w.unit(two).body_.position;
    play(w, 6, order(two, Move(Vec3(0, 1, 0), 0)));
    assert(length(w.unit(two).body_.position - from) > 0.3f);
}
