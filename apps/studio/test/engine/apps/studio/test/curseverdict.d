/// "You are already dead" and the word that must be obeyed, on the real rows. Worked out by hand: a Force of 6 adds 4%.
module engine.apps.studio.test.curseverdict;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.apps.studio.test.rows : castSteps;
import engine.core.math : length, Vec3;
import engine.game.cast_ : whyNot;
import engine.game.damage : Hit;
import engine.game.defs;
import engine.game.events;
import engine.game.forms : current;
import engine.game.launch : trigger;
import engine.game.marks : marksOn;
import engine.game.step : Move, step, StopAttack, UseSpell;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any, count, filter, map, sum;
import std.array : array;
import std.conv : text;
import std.math : PI;
import std.sumtype : match;

private enum blader = ClassId(8), hexer = ClassId(9), melee = ClassId(3), caster = ClassId(4);
private enum one = UnitId(1), two = UnitId(2);
private enum mark = SpellId(129), cut = SpellId(130), execute = SpellId(131), chain = SpellId(132), hex = SpellId(139), pin = SpellId(61), shard = SpellId(65),
    guard = SpellId(133), dead = SpellId(350), line = SpellId(351), sheathe = SpellId(352), command = SpellId(353), still = SpellId(354),
    quiet = SpellId(355), now = SpellId(356), broken = SpellId(357);

private bool has(World w, UnitId who, SpellId spell) => w.unit(who).auras.any!(a => a.spell == spell);
private int marks(World w) => marksOn(w, one, w.unit(two));
private int lines(World w)
{
    foreach (ref aura; w.unit(two).auras)
        if (aura.spell == dead)
            return aura.stacks;
    return 0;
}

private World apart(ClassId first, ClassId other, float gap, int branded)
{
    auto w = duel(first, 3, other);
    w.unit(one).body_.position = Vec3(-gap / 2, -3, 0);
    w.unit(two).body_.position = Vec3(gap / 2, -3, 0);
    foreach (_; 0 .. branded)
        trigger(w, w.unit(one), mark, two);
    assert(marks(w) == branded);
    return w;
}

/// The blow has landed, and the lines are there.
private World struck(int branded, bool stunned = false)
{
    auto w = apart(blader, melee, 3, branded);
    if (stunned)
        trigger(w, w.unit(one), pin, two);
    const hits = play(w, castSteps(w, one, execute) + 1, use(one, execute.value), order(one, StopAttack()), order(two, StopAttack()))
        .filter!(h => h.spell == execute).array;
    assert(hits.length == 1 && hits[0].amount == 5200, text(hits));     // also on whoever is stunned
    assert(lines(w) == branded && !marks(w), text(lines(w)));
    return w;
}

unittest // Five marks are five lines. After four seconds they open as one blow, 5 x 8,000 x 1.04, no more on whoever is stunned.
{
    foreach (stunned; [false, true])
    {
        auto w = struck(5, stunned);
        assert(!play(w, 230).any!(h => h.spell == line));
        const hits = play(w, 30).filter!(h => h.spell == line).array;
        assert(hits.length == 1 && hits[0].amount == 41_600, text(hits));
        assert(!has(w, two, dead));
    }
}

unittest // One of the Hundred Cuts and a Second Impact add a line each, and the end does not move. Four of them, a Second Impact and a Chain would make eleven: ten is the most, 83,200.
{
    auto w = struck(5);
    const ends = w.unit(two).auras.filter!(a => a.spell == dead).front.ends;
    w.unit(one).globalCooldownEnds = w.now;
    play(w, 1, use(one, cut.value));
    assert(lines(w) == 6, text(lines(w)));
    trigger(w, w.unit(one), SpellId(182), two);        // Second Impact
    play(w, 31);
    assert(lines(w) == 7 && w.unit(two).auras.filter!(a => a.spell == dead).front.ends == ends);
    foreach (_; 0 .. 3)
        play(w, 32, use(one, cut.value));
    assert(lines(w) == 10, text(lines(w)));
    trigger(w, w.unit(one), chain, two);
    assert(lines(w) == 10);
    const hits = play(w, 130).filter!(h => h.spell == line).array;
    assert(hits.length == 1 && hits[0].amount == 83_200, text(hits));
}

unittest // Execute's button is Sheathe meanwhile. Not in the first second, and then all lines open at once and never again.
{
    auto w = struck(3);
    assert(current(w, w.unit(one), execute) == sheathe);
    assert(whyNot(w, w.unit(one), sheathe, two, false) != CastFailure.none);
    play(w, 62);
    assert(whyNot(w, w.unit(one), sheathe, two, false) == CastFailure.none);
    const hits = play(w, 1, use(one, execute.value)).filter!(h => h.spell == line).array;
    assert(hits.length == 1 && hits[0].amount == 24_960 && !has(w, two, dead), text(hits));
    assert(!play(w, 240).any!(h => h.spell == line));
    assert(current(w, w.unit(one), execute) == execute);
}

/// The word has fallen on somebody who runs, or stands.
private World ordered(bool runs, int branded = 5)
{
    auto w = apart(hexer, caster, 12, branded);
    if (runs)
        play(w, 1, order(two, Move(Vec3(0, 1, 0), PI)));
    play(w, castSteps(w, one, command) + 1, use(one, command.value));
    w.unit(two).body_.position.y = -3;              // a wall is not far
    assert(has(w, two, still) == runs && has(w, two, quiet) == !runs && marks(w) == branded);
    return w;
}

unittest // Don't Move: whoever runs on goes off after the free half second and three yards, 0.86 s at 8.33 yards a second. (20,000 + 5 x 14,000) x 1.04, and the marks are gone.
{
    auto w = ordered(true);
    int steps;
    const(Damaged)[] hits;
    while (!hits.length && ++steps < 200)
        hits = play(w, 1).filter!(h => h.spell == broken).array;
    assert(steps >= 50 && steps <= 54, text(steps));
    assert(hits.length == 1 && hits[0].amount == 93_600 && !marks(w) && !has(w, two, still), text(hits));
    assert(!play(w, 200).any!(h => h.spell == broken));
}

unittest // Whoever stops in time keeps the marks and takes nothing. An ability is allowed.
{
    auto w = ordered(true);
    play(w, 25);
    auto hits = play(w, 1, order(two, Move(Vec3.init, PI)), use(two, shard.value)).array;
    hits ~= play(w, 200);
    assert(!hits.any!(h => h.spell == broken || h.spell == now) && marks(w) == 5, text(hits));
}

unittest // Whoever is thrown has not moved by itself.
{
    auto w = ordered(true);
    play(w, 1, order(two, Move(Vec3.init, PI)));
    play(w, 32);
    enum push = SpellId(167);
    trigger(w, w.unit(one), push, two);
    const from = w.unit(two).body_.position;
    const hits = play(w, 40);
    assert(w.unit(two).body_.position.x - from.x > 5 && !hits.any!(h => h.spell == broken), text(w.unit(two).body_.position));
}

unittest // Don't Act: an ability in the first half second is free, a later one is not. Running is.
{
    foreach (late; [false, true])
    {
        auto w = ordered(false, 2);
        play(w, late ? 40 : 10, order(two, Move(Vec3(0, 1, 0), PI)));
        const hits = play(w, 2, use(two, shard.value)).filter!(h => h.spell == broken).array;
        assert(hits.length == late, text(late, hits));
        if (late)
            assert(hits[0].amount == 49_920);       // (20,000 + 2 x 14,000) x 1.04
        assert(marks(w) == (late ? 0 : 2));
    }
}

unittest // The key again sets the marks off as they are, (10,000 + 5 x 7,000) x 1.04, and the word no longer binds. 15 Malice for each and 6% more.
{
    auto w = ordered(false);
    assert(current(w, w.unit(one), command) == now);
    play(w, 32);
    const hits = play(w, 1, use(one, command.value)).filter!(h => h.spell == now).array;
    assert(hits.length == 1 && hits[0].amount == 46_800, text(hits));
    assert(!marks(w) && !has(w, two, quiet) && w.unit(one).powers[Power.spite].whole == 79);
    assert(!play(w, 60, use(two, shard.value)).any!(h => h.spell == broken));
}

unittest // Caught in the act: a Cut or a Hex on somebody who winds up leaves two marks, and otherwise one.
{
    foreach (own; [blader, hexer])
        foreach (winds; [false, true])
        {
            auto w = apart(own, caster, 3, 0);
            if (winds)
                play(w, 10, use(two, 59));
            assert(w.unit(two).isCasting == winds);
            play(w, 1, use(one, own == blader ? cut.value : hex.value), order(one, StopAttack()));
            assert(marks(w) == 1 + winds, text(own, winds, marks(w)));
        }
}

unittest // The client shows what is already lost: five lines of 8,320 on the health of whoever carries them.
{
    import engine.client.doom : doomOf;
    import std.math : abs;
    auto w = struck(5);
    assert(abs(doomOf(w, w.unit(two)) - 41_600 / w.unit(two).stat(Stat.maxHealth)) < 0.001);
    assert(doomOf(w, w.unit(one)) == 0);
}

unittest // After the word has gone off the button is Command again, not ready yet, and new marks wait for it.
{
    auto w = ordered(false);
    play(w, 32);
    assert(play(w, 1, use(one, command.value)).any!(h => h.spell == now));
    trigger(w, w.unit(one), mark, two);
    play(w, 1);
    assert(current(w, w.unit(one), command) == command && whyNot(w, w.unit(one), command, two, false) != CastFailure.none);
    assert(!play(w, 60, use(one, command.value)).any!(h => h.spell == now) && marks(w) == 1);
}

unittest // Don't Move counts a leap and a step of one's own: a Cut from seven yards goes four, a Decoy leaves one eight yards behind.
{
    enum decoy = SpellId(247);
    foreach (spell; [cut, decoy])
    {
        auto w = apart(hexer, spell == cut ? blader : hexer, 7, 2);
        trigger(w, w.unit(one), still, two);
        play(w, 32);
        const from = w.unit(two).body_.position;
        const hits = play(w, 30, order(two, UseSpell(spell, one)), order(two, StopAttack())).filter!(h => h.spell == broken).array;
        assert(length(w.unit(two).body_.position - from) > 3, text(spell, w.unit(two).body_.position));
        assert(hits.length == 1 && hits[0].amount == 49_920 && !marks(w), text(spell, hits));       // (20,000 + 2 x 14,000) x 1.04
    }
}

unittest // Computers obey once they have seen the word, also in the middle of a cast: whoever has begun nothing in that time never pays.
{
    import engine.apps.studio.test.practice : drill;
    foreach (other; [3, 4, 5, 7, 8, 9, 10, 11])
        foreach (word; [still, quiet])
            foreach (seed; 0 .. 6)
            {
                auto w = apart(hexer, ClassId(cast(ushort) other), 12, 1);
                auto mind = drill(w, seed + 1, two);
                foreach (_; 0 .. 60 + seed * 23)
                    step(w, mind.think(w, two, one));
                if (!w.unit(two).alive || w.zones.length)
                    continue;
                trigger(w, w.unit(one), word, two);
                bool pays, flees;           // the first half second is free, and it knows after a quarter of one
                foreach (i; 0 .. 185)
                {
                    step(w, mind.think(w, two, one));
                    flees |= w.zones.length > 0;    // out of something that burns it goes, whatever it was told
                    foreach (ref event; w.events)
                        event.match!((const Damaged hit) { pays |= hit.spell == broken; }, (const _) {});
                }
                assert(!pays || flees, text(other, " ", word, " ", seed));
            }
}

unittest // At 30% health or less the lines count twice, and the black part says so. The dead open nothing.
{
    import engine.apps.studio.test.talents : with_;
    import engine.client.doom : doomOf;
    import std.math : abs;
    enum seven = SpellId(274);
    auto w = with_(blader, seven, melee);
    trigger(w, w.unit(one), dead, two, 5);
    const most = w.unit(two).stat(Stat.maxHealth);
    const share = doomOf(w, w.unit(two));
    assert(share > 0);
    w.unit(two).health = cast(int)(most * 0.25);
    assert(abs(doomOf(w, w.unit(two)) - 2 * share) < 0.001);
    w.unit(one).alive = false;
    assert(doomOf(w, w.unit(two)) == 0);
}
