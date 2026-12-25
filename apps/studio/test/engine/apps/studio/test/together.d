/// Where the rules of two pages meet: long controls, quick forms, Hundred Cuts, spirits, natures and the spellbook. PLANS.md, sections 48, 49, 54, 55, 62 and 63.
/// On the real rows, worked out by hand. A Force of 6 adds 4%.
module engine.apps.studio.test.together;

import engine.apps.studio.test.bookcategories : ourClasses;
import engine.apps.studio.test.bookcombos : bookOf;
import engine.apps.studio.test.given : given, has;
import engine.apps.studio.test.livingweapon : order, play, use;
import engine.apps.studio.test.rows : castSteps;
import engine.apps.studio.test.tooltips : tipsOf;
import engine.core.math : Vec3;
import engine.core.time : Ticks;
import engine.game.cast_ : timesOf, whyNot;
import engine.game.defs;
import engine.game.events;
import engine.game.forms : current, leapOf;
import engine.game.launch : trigger;
import engine.game.marks : marksOn;
import engine.game.space : limitsOf, rangeOf;
import engine.game.step : StopAttack;
import engine.game.unit;
import engine.game.uses : stored;
import engine.game.world : World;
import std.algorithm : canFind, filter, map;
import std.array : array;
import std.conv : text;
import std.math : isClose;

private enum one = UnitId(1), two = UnitId(2);
private enum weapon = ClassId(3), machine = ClassId(5), curse = ClassId(8), hexer = ClassId(9);
private enum sleep = SpellId(470), swallow = SpellId(471), blackout = SpellId(472), prison = SpellId(473), chains = SpellId(136);
private enum slash = SpellId(53), harden = SpellId(62), crack = SpellId(229), elbow = SpellId(451), lash = SpellId(456);
private enum mark = SpellId(129), cut = SpellId(130), execute = SpellId(131), hundred = SpellId(450);
private enum echo = SpellId(501), patience = SpellId(504), substitute = SpellId(507);
private enum heavy = SpellId(562), near = SpellId(563), swift = SpellId(565), far = SpellId(566), awakening = SpellId(400), awakened = SpellId(410);

private double pace(World w) => limitsOf(w, w.unit(two)).forward;

unittest // Five heavy marks bite a sleeper awake, and the 40% stay. In the prison they do nothing for its whole time, and whoever comes out is as slow as before
{
    const free = pace(given(curse, null, weapon));
    foreach (id; [sleep, prison])
    {
        auto w = given(curse, null, weapon);
        foreach (_; 0 .. 5)
            trigger(w, w.unit(one), mark, two);
        trigger(w, w.unit(one), id, two);
        assert(has(w, two, id) && limitsOf(w, w.unit(two)).held);
        const health = w.unit(two).health;
        uint steps;
        while (has(w, two, id))
        {
            assert(w.unit(two).health == health);
            play(w, 1, steps ? null : [order(one, StopAttack())]);
            steps++;
        }
        assert(id == sleep ? steps <= 181 && w.unit(two).health < health : steps > 240, text(steps));     // they bite every 3 s
        assert(marksOn(w, one, w.unit(two)) == 5 && isClose(pace(w) / free, 0.6, 1e-5) && !limitsOf(w, w.unit(two)).held);
    }
}

unittest // Substitute is for stuns alone, as its page says: out of a long control Harden is no way, also not when a stun lies on top. After the sleep it is again
{
    foreach (id; [sleep, swallow, blackout, prison])
    {
        auto w = given(weapon, [substitute], hexer);
        w.unit(one).powers[w.rules.spell(harden).power].parts = 4 * powerUnit;
        trigger(w, w.unit(two), chains, one);
        assert(has(w, one, chains) && whyNot(w, w.unit(one), harden, UnitId.init, false) == CastFailure.none);
        trigger(w, w.unit(two), id, one);
        assert(has(w, one, id) && whyNot(w, w.unit(one), harden, UnitId.init, false) == CastFailure.lost, text(id));
    }
}

unittest // Echo: its second half has struck already, so it wakes whoever fell asleep in between. The prison is shut to it
{
    foreach (id; [sleep, prison])
    {
        auto w = given(weapon, [echo], hexer);
        play(w, 1, use(one, slash.value), order(one, StopAttack()));
        trigger(w, w.unit(one), id, two);
        const health = w.unit(two).health;
        play(w, 29);
        assert(has(w, two, id) && w.unit(two).health == health);
        play(w, 2);
        assert(has(w, two, id) == (id == prison) && health - w.unit(two).health == (id == prison ? 0 : 4680), text(health - w.unit(two).health));
    }
}

unittest // The long controls reach 25 yards: 15 with Near and 31 with Far. No nature makes their 1.5 s longer or shorter
{
    foreach (row; [[4, 471], [7, 472], [9, 470], [10, 473]])
        foreach (i, nature; [SpellId(560), near, far, heavy, swift])
        {
            auto w = given(ClassId(row[0]), [nature], weapon), plain = given(ClassId(row[0]), null, weapon);
            const spell = w.rules.spell(SpellId(row[1]));
            assert(rangeOf(w, w.unit(one), spell) == [25, 15, 31, 25, 25][i] && timesOf(w, w.unit(one), spell).castMs == timesOf(plain, plain.unit(one), spell).castMs);
        }
}

/// What comes of holding the main attack down for so many blows.
private SpellId[] held(World w, SpellId button, size_t blows)
{
    SpellId[] all;
    while (all.length < blows)
        foreach (hit; play(w, 1, use(one, button.value), order(one, StopAttack())))
        {
            w.unit(two).health = cast(int) w.unit(two).stat(Stat.maxHealth);
            if (hit.spell == slash || hit.spell == elbow)
            {
                all ~= hit.spell;
                assert(hit.spell != elbow || hit.amount == 5200, text(hit));        // whatever the nature
            }
        }
    return all;
}

unittest // Swift with the quick form: a Slash every 42 steps, an Elbow Blade 59, a use back after 80. At 0, 42, 84, 126, 168 it is Slash, at 210 the first Elbow Blade
{
    const h = slash, l = elbow;
    const blows = held(given(weapon, [swift], hexer), slash, 16);
    assert(blows == [h, h, h, h, h, l, h, l, h, h, l, h, l, h, h, l], text(blows));
}

unittest // Patience with the quick form: three Slashes, then the quick one until 3 s after the last Slash, which are 180 steps. It costs no use and makes nothing wait anew
{
    const h = slash, l = elbow;
    const blows = held(given(weapon, [patience], hexer), slash, 12);
    assert(blows == [h, h, h, l, l, l, h, h, h, l, l, l], text(blows));
}

unittest // The whip's quick form is as the other quick forms: 5,000, a second and 15 yards with every nature. Crack is a Slash, and goes 4 yards further with Far
{
    foreach (nature; [SpellId(560), heavy, swift, near, far])
    {
        auto w = given(weapon, [nature], hexer);
        w.unit(one).stats[Stat.blowHaste] = 0;
        const quick = w.rules.spell(lash);
        w.unit(one).body_.position = Vec3(-10, -3, 0);          // 10 yards: neither near nor far
        const health = w.unit(two).health;
        trigger(w, w.unit(one), lash, two);
        assert(health - w.unit(two).health == 5200, text(nature, " ", health - w.unit(two).health));
        assert(timesOf(w, w.unit(one), quick).globalMs == 1000 && rangeOf(w, w.unit(one), quick) == 15);
        assert(rangeOf(w, w.unit(one), w.rules.spell(crack)) == (nature == far ? 19 : 15));
    }
}

unittest // Far makes Slash leap 12 yards instead of 8, and Awakened Slash 16 instead of 12. Elbow Blade stands in for them and leaps from as far, or nobody could go on at 11 yards
{
    foreach (high; [false, true])
        foreach (nature; [SpellId(560), far])
        {
            auto w = given(weapon, [nature], hexer);
            if (high)
                trigger(w, w.unit(one), awakening, one);
            assert(leapOf(w.rules, w.unit(one), w.rules.spell(high ? awakened : slash)) == 8 + 4 * high + 4 * (nature == far), text(high, nature));
            assert(leapOf(w.rules, w.unit(one), w.rules.spell(elbow)) == 8 + 4 * high + 4 * (nature == far), text(high, nature));
        }
}

unittest // Hundred Cuts is a Cut, so it follows Heavy and Swift: 6,240 every 30 steps, 9,360 every 45. Half a second is as short as it gets, so Swift changes nothing and costs nothing. It is there without a use too
{
    foreach (i, nature; [SpellId(560), heavy, swift])
    {
        auto w = given(curse, [nature], weapon);
        foreach (_; 0 .. 5)
            trigger(w, w.unit(one), mark, two);
        play(w, castSteps(w, one, execute) + 1, use(one, execute.value), order(one, StopAttack()));
        play(w, 40);            // what is left of the global cooldown of Execute, also with Heavy
        w.unit(one).uses[cut] = Stored(0, w.now + Ticks(6000));
        assert(current(w, w.unit(one), cut) == hundred, text(current(w, w.unit(one), cut)));
        long[] at;
        foreach (_; 0 .. 100)
        {
            foreach (hit; play(w, 1, use(one, cut.value), order(one, StopAttack())).filter!(hit => hit.spell == hundred))
            {
                assert(hit.amount == [6240, 9360, 6240][i], text(nature, hit));
                at ~= w.now.number;
            }
        }
        assert(at.length >= 3 && at[1] - at[0] == [30, 45, 30][i] && at[2] - at[1] == at[1] - at[0] && stored(w.unit(one), w.rules.spell(cut)).count == 0, text(nature, at));
    }
}

unittest // The spellbook: a nature and a technique stand once, under what is always active. The button that they change stays under its own heading, and its tooltip has the new numbers
{
    const book = bookOf(weapon, ["Swift"]), plain = bookOf(weapon);
    assert(book.filter!(row => row.title == "Swift" && row.passive && row.heading.title == "Always active").array.length >= 1);
    assert(book.filter!(row => row.title == "Slash").array.length == 1 && book.filter!(row => row.title == "Slash").front.heading.title == "Attack");
    auto w = given(weapon, [swift], hexer);
    const tip = tipsOf(w).buttonTooltip(w, one, slash).description;
    assert(tip.canFind("7,405"), tip);           // its global cooldown goes from 0.97 s to 0.7, 0.835 of a third: 9,000 less 20.9%, and 4% more from Force
    const star = bookOf(ClassId(10), ["Second Star"]);
    assert(star.filter!(row => row.title == "Second Star" && row.heading.title == "Always active").array.length == 1, text(star.map!(row => row.title)));
    assert(star.filter!(row => row.title == "Meteor" && row.heading.title == "Burst").array.length == 1);
}

unittest // Natures change how strong, how often and how far. What sets up what stays the same for every spec
{
    foreach (class_; ourClasses)
    {
        const plain = bookOf(class_);
        foreach (chosen; [["Heavy"], ["Swift", "Leaning Near"], ["Fate"], ["Far"]])
        {
            const book = bookOf(class_, chosen);
            foreach (ref row; plain)
            {
                const same = book.filter!(other => other.spell == row.spell).front;
                assert(same.first == row.first && same.then == row.then, text(class_.value, chosen, row.title));
            }
        }
    }
}

unittest // What a spirit borrows stands in the book of whoever wears it, once and under its own heading, and in nobody else's
{
    foreach (row; [["Shed Skin", "3", "4", "6"], ["Camouflage", "5", "7"], ["Small Circle", "8", "9", "11"], ["Float", "10", "12"]])
        foreach (class_; ourClasses)
        {
            const own = row[1 .. $].canFind(text(class_.value));
            size_t shown(const string[] worn) => bookOf(class_, worn).filter!(one => one.title == row[0]).array.length;
            assert(shown(null) <= own && shown([row[0]]) == (own ? shown(null) : 1), text(class_.value, row, shown(null), shown([row[0]])));
        }
}
