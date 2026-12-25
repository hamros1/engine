/// The quick form that a main button is while it cannot be paid for, and the wound's time on a button. PLANS.md, section 49. A Force of 6 adds 4%, and the 8 of the psychic 8%.
module engine.apps.studio.test.fillers;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.tooltips : tipsOf;
import engine.client.turns : noteOf;
import engine.core.input : Key;
import engine.core.math : Vec3;
import engine.core.time : Ticks;
import engine.game.cast_ : whyNot;
import engine.game.defs;
import engine.game.events;
import engine.game.forms : baseOf, current, isStandIn;
import engine.game.launch : trigger;
import engine.game.powers : gain;
import engine.game.step : StopAttack;
import engine.game.unit;
import engine.game.uses : restoreUse, spendUse, stored;
import engine.game.world : World;
import std.algorithm : canFind, countUntil, filter, map, max;
import std.array : array;
import std.conv : text;
import std.math : abs;

private enum one = UnitId(1), two = UnitId(2);
private enum slash = SpellId(53), rend = SpellId(54), shard = SpellId(65), strike = SpellId(94), hex = SpellId(139), debris = SpellId(147);
private enum elbow = SpellId(451), jab = SpellId(452), splinter = SpellId(453), nail = SpellId(454), pebble = SpellId(455), lash = SpellId(456);

/// Its class, the main button, the quick form, what that does, its global cooldown in ms, and the ultimate.
package struct Case
{
    uint class_;
    SpellId heavy, light;
    int damage;
    uint globalMs;
    SpellId ultimate;
}

package immutable Case[] cases = [
    Case(3, slash, elbow, 5_200, 1000, SpellId(71)), Case(5, strike, jab, 5_200, 1000, SpellId(103)), Case(4, shard, splinter, 8_320, 1200, SpellId(72)),
    Case(9, hex, nail, 8_320, 1200, SpellId(145)), Case(10, debris, pebble, 8_640, 1200, SpellId(155))];

private SpellId now(World w, const ref Case c) => current(w, w.unit(one), c.heavy);

/// Nothing left to pay with, and no use on its way back for the length of a test.
package void drain(World w, const ref Case c)
{
    const spell = w.rules.spell(c.heavy);
    if (spell.maxUses)
        w.unit(one).uses[c.heavy] = Stored(0, w.now + Ticks(6000));
    else
        w.unit(one).powers[spell.power].parts = 0;
}

package long until(World w, SpellId spell)
{
    foreach (ref cd; w.unit(one).cooldowns)
        if (cd.spell == spell)
            return max(0, (cd.ends - w.now).count);
    return 0;
}

unittest // Held down: the store of three and the uses that come back meanwhile are four Slashes 59 steps apart, and then heavy, light, heavy, light
{
    foreach (ref c; cases[0 .. 2])
    {
        auto w = duel(ClassId(c.class_), 3, ClassId(9));
        SpellId[] blows;
        foreach (_; 0 .. 11 * 60)
        {
            if (c.class_ == 5)          // Heat would make it quicker, and at 50 the button is Barrage
                w.unit(one).powers[Power.heat].parts = 0;
            foreach (hit; play(w, 1, use(one, c.heavy.value), order(one, StopAttack())))
                if (hit.spell == c.heavy || hit.spell == c.light)
                    blows ~= hit.spell;
        }
        const h = c.heavy, l = c.light;
        assert(blows[0 .. 11] == [h, h, h, h, l, h, l, h, l, h, l], text(blows));
    }
}

unittest // An empty store or no rubble: the quick form, at once, for nothing, and exactly 1,000 ms off the ultimate for each hit
{
    foreach (ref c; cases)
    {
        auto w = duel(ClassId(c.class_), 3, ClassId(3));
        assert(now(w, c) == c.heavy, text(c.heavy));
        drain(w, c);
        assert(now(w, c) == c.light && isStandIn(w, w.unit(one), c.light) && !isStandIn(w, w.unit(one), c.heavy));
        w.unit(one).cooldowns = [Cooldown(c.ultimate, w.now + Ticks(1000)), Cooldown(SpellId(70), w.now + Ticks(1000))];
        const before = w.unit(one).powers, at = w.now;
        const hits = play(w, 1, use(one, c.heavy.value), order(one, StopAttack()))
            ~ play(w, 40);
        const mine = hits.filter!(h => h.spell == c.light).array;
        assert(mine.length == 1 && mine[0].amount == c.damage && mine[0].outcome == Outcome.hit, text(c.light, hits));
        const gone = (w.now - at).count;
        assert(until(w, c.ultimate) == 1000 - 60 - gone && until(w, SpellId(70)) == 1000 - gone, text(c.light, until(w, c.ultimate)));
        assert(stored(w.unit(one), w.rules.spell(c.heavy)).count == 0);
        assert(w.rules.spell(c.light).globalCooldownMs == c.globalMs && !w.rules.spell(c.light).castMs);
        const kind = w.rules.spell(c.light), main = w.rules.spell(c.heavy);
        assert(kind.range == main.range && kind.leapsFrom == main.leapsFrom && kind.schools == main.schools && kind.defense == main.defense
            && kind.flags == main.flags);
        if (c.light == jab)
            assert(w.unit(one).powers[Power.heat].whole == before[Power.heat].whole + 6);
        if (c.light == splinter)
            assert(w.unit(one).powers[Power.growths].whole >= before[Power.growths].whole);
        if (c.light == nail)
            assert(!w.unit(two).auras.canFind!(a => a.caster == one), text(w.unit(two).auras.map!(a => a.spell)));
    }
}

unittest // Never below ready, and a miss brings nothing closer
{
    foreach (ref c; cases)
        foreach (misses; [false, true])
        {
            auto w = duel(ClassId(c.class_), 3, ClassId(3), misses);
            drain(w, c);
            w.unit(one).cooldowns = [Cooldown(c.ultimate, w.now + Ticks(misses ? 1000 : 45))];
            const at = w.now;
            play(w, 1, use(one, c.heavy.value), order(one, StopAttack()));
            play(w, 40);
            assert(until(w, c.ultimate) == (misses ? 1000 - (w.now - at).count : 0), text(c.light, " ", misses, " ", until(w, c.ultimate)));
        }
}

unittest // Too few growths with uses left: Splinter, which costs neither. With both again it is a Shard
{
    auto w = duel(ClassId(4), 3, ClassId(3));
    const spell = w.rules.spell(shard);
    w.unit(one).powers[Power.growths].parts = 0;
    assert(stored(w.unit(one), spell).count == 3 && current(w, w.unit(one), shard) == splinter);
    gain(w, w.unit(one), Power.growths, 1);
    assert(current(w, w.unit(one), shard) == shard);
    foreach (_; 0 .. 3)
        spendUse(w, w.unit(one), spell);
    assert(current(w, w.unit(one), shard) == splinter);
    restoreUse(w.unit(one), spell);
    assert(current(w, w.unit(one), shard) == shard);
}

unittest // The use returns in the middle of the global cooldown: in that very step the button is the main attack, and the press that waits is one
{
    auto w = duel(ClassId(3), 3, ClassId(9));
    const start = w.now;
    w.unit(one).uses[slash] = Stored(0, start + Ticks(30));
    play(w, 1, use(one, slash.value), order(one, StopAttack()));
    foreach (i; 1 .. 30)
    {
        assert(current(w, w.unit(one), slash) == elbow, text(i));
        play(w, 1);
    }
    play(w, 1);                 // the step of the return
    assert(current(w, w.unit(one), slash) == slash);
    play(w, 15);
    const hits = play(w, 1, use(one, slash.value)) ~ play(w, 20);
    assert(hits.filter!(h => h.spell == slash).array.length == 1 && !hits.canFind!(h => h.spell == elbow), text(hits));
}

unittest // A press that asked for the quick form just before the use is back becomes the main attack when its turn comes
{
    auto w = duel(ClassId(3), 3, ClassId(9));
    w.unit(one).uses[slash] = Stored(0, w.now + Ticks(55));
    play(w, 1, use(one, slash.value), order(one, StopAttack()));
    play(w, 45);
    assert(current(w, w.unit(one), slash) == elbow);
    const hits = play(w, 1, use(one, elbow.value)) ~ play(w, 25);
    assert(hits.filter!(h => h.spell == slash).array.length == 1 && !hits.canFind!(h => h.spell == elbow), text(hits));
}

unittest // A lit form that costs nothing wins over the quick one: Crystal Rain without uses and without growths, Resonant Hex, and Barrage takes a use like Strike
{
    enum luckyRain = SpellId(381), luckyHex = SpellId(369), barrage = SpellId(203);
    auto w = duel(ClassId(4), 3, ClassId(3));
    drain(w, cases[2]);
    w.unit(one).powers[Power.growths].parts = 0;
    SpellId lights(World world, SpellId form)       // the aura that lights this form up
    {
        foreach (ref effect; world.rules.tables.effects)
            if (effect.aura == AuraKind.overrides && effect.triggerSpell == form && world.rules.spell(effect.spell).durationMs)
                return effect.spell;
        assert(0, text(form));
    }
    trigger(w, w.unit(one), lights(w, luckyRain), one);
    assert(current(w, w.unit(one), shard) == luckyRain);
    w = duel(ClassId(9), 3, ClassId(3));
    drain(w, cases[3]);
    trigger(w, w.unit(one), lights(w, luckyHex), one);
    assert(current(w, w.unit(one), hex) == luckyHex);
    w = duel(ClassId(5), 3, ClassId(3));
    gain(w, w.unit(one), Power.heat, 60);
    assert(current(w, w.unit(one), strike) == barrage);
    drain(w, cases[1]);
    assert(current(w, w.unit(one), strike) == jab);
}

unittest // Overheated is not empty: nothing on the button works until it is over, and it stays the main attack
{
    enum shutdown = SpellId(224);
    auto w = duel(ClassId(5), 3, ClassId(3));
    trigger(w, w.unit(one), shutdown, one);
    assert(current(w, w.unit(one), strike) == strike && whyNot(w, w.unit(one), strike, two, false) != CastFailure.none);
    drain(w, cases[1]);
    assert(current(w, w.unit(one), strike) == jab && whyNot(w, w.unit(one), jab, two, false) != CastFailure.none);
}

unittest // Both healers have the button as it was
{
    foreach (pair; [[6u, shard.value], [11u, hex.value]])
    {
        auto w = duel(ClassId(pair[0]), 3, ClassId(3));
        w.unit(one).uses[SpellId(pair[1])] = Stored(0, w.now + Ticks(600));
        foreach (ref power; w.unit(one).powers)
            power.parts = 0;
        assert(current(w, w.unit(one), SpellId(pair[1])) == SpellId(pair[1]));
        assert(whyNot(w, w.unit(one), SpellId(pair[1]), two, false) != CastFailure.none);
    }
}

unittest // While running
{
    foreach (ref c; cases)
    {
        auto w = duel(ClassId(c.class_), 3, ClassId(3));
        drain(w, c);
        w.unit(one).body_.velocity = Vec3(0, 7, 0);
        assert(whyNot(w, w.unit(one), c.light, two, false) == CastFailure.none, text(c.light));
    }
}

unittest // The spellbook and the tooltip say it in words
{
    auto w = duel(ClassId(10), 3, ClassId(3));
    auto tips = tipsOf(w);
    assert(tips.noteOf(w, w.unit(one), debris).canFind("When empty: Pebble"), tips.noteOf(w, w.unit(one), debris));
    const tip = tips.buttonTooltip(w, one, debris).description;
    assert(tip.canFind("When empty: Pebble. Flicks a stone, also while you run: 8,640 damage"), tip);
    assert(tip.canFind("brings your ultimate 1 second closer"), tip);
    w = duel(ClassId(5), 3, ClassId(3));            // two forms: each with its condition
    const both = tipsOf(w).buttonTooltip(w, one, strike).description;
    assert(both.canFind("From 50 Heat: Barrage. ") && both.canFind("When empty: Piston Jab. "), both);
}

private void tap(Pair pair, Key key)
{
    pair.key(0, key);
    pair.key(0, key, false);
}

unittest // Both ends through the wire: the picture of the button is that of the form the server has, but for the way there and back, and never flickers
{
    foreach (delay; [false, true])
        foreach (ref c; cases)
        {
            auto pair = new Pair(delay, ClassId(c.class_), ClassId(3), c.class_ == 3 || c.class_ == 5 ? 3 : 8, "free");
            auto server = cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);
            tap(pair, Key.tab);
            pair.run(15);
            uint apart, most, lights, changes;
            bool before;
            foreach (i; 0 .. 1500)
            {
                if (i % 5 == 0)
                    tap(pair, Key.digit1);
                pair.run(1);
                const form = current(server, server.unit(one), c.heavy);
                const slot = pair.windows[0].screen.slots[0];
                const same = slot.standsIn == isStandIn(server, server.unit(one), form);
                apart = same ? 0 : apart + 1;
                most = apart > most ? apart : most;
                lights += slot.standsIn;
                changes += slot.standsIn != before;
                before = slot.standsIn;
            }
            assert(most <= (delay ? 20 : 4), text(c.light, " ", delay, " ", most));
            if (c.light != pebble)          // rubble lasts longer
                assert(lights && changes >= 4 && changes < 40, text(c.light, " ", delay, " ", lights, " ", changes));
        }
}

unittest // The ultimate's sweep goes on when it comes closer, and does not begin again. The client learns of the second from the server
{
    foreach (delay; [false, true])
    {
        auto pair = new Pair(delay, ClassId(5), ClassId(3), 3, "free");
        auto server = cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);
        tap(pair, Key.tab);
        pair.run(15);
        gain(server, server.unit(one), Power.heat, 60);
        pair.run(20);
        tap(pair, Key.digit8);
        pair.run(560);          // until Overdrive is over
        auto slot = () => pair.windows[0].screen.slots[7];
        const total = slot().cooldownTotal;
        assert(total > 59 && total <= 60, text(total));
        uint quick;
        foreach (i; 0 .. 900)
        {
            if (i % 5 == 0)
                tap(pair, Key.digit1);
            pair.run(1, null);
            quick += server.unit(two).health > 0 && pair.windows[0].screen.slots[0].standsIn;
            assert(slot().cooldownTotal == total, text(i, " ", slot().cooldownTotal));
        }
        pair.run(30);
        const right = until(server, SpellId(103)) / 60.0;
        assert(quick && abs(slot().cooldownLeft - right) < 0.3 && right < 60 - (560 + 930) / 60.0 - 2, text(slot().cooldownLeft, " ", right));
    }
}

unittest // Rend's button: nine seconds of blood on whoever is the target now, by oneself, and nothing without that target
{
    auto pair = new Pair(false, ClassId(3), ClassId(4), 3, "free");
    tap(pair, Key.tab);
    pair.run(15);
    auto slot = () => pair.windows[0].screen.slots[1];
    assert(!slot().lasts && !slot().lastsTotal);
    tap(pair, Key.digit2);
    pair.run(70);
    assert(slot().lastsTotal == 9 && slot().lasts > 7.7 && slot().lasts < 9 && !slot().cooldownLeft, text(slot().lasts));
    pair.run(120);
    assert(slot().lasts > 5.7 && slot().lasts < 7);
    foreach (i, ref other; pair.windows[0].screen.slots)
        assert(i == 1 || !other.lasts, text(i));
    pair.key(0, Key.escape);
    pair.run(10);
    assert(!slot().lasts);
}

unittest // Rows that make no sense are refused
{
    import engine.apps.studio.test.rows : even;
    import engine.assets.content : Content;
    import engine.game.rules : Rules, RulesException;
    import std.exception : assertThrown;
    foreach (mode; 0 .. 8)
    {
        auto tables = even(Content.named("../..", "free").load!Tables);
        foreach (ref row; tables.effects)
        {
            const empty = row.triggerSpell == elbow, closer = row.kind == EffectKind.hastenCooldown && row.spell == elbow;
            if (empty && mode == 1)
                row.needsPower = 10;
            if (empty && mode == 2)
                row.triggerSpell = rend;            // no form of a button
            if (row.triggerSpell == lash && mode == 7)
                row.insteadOf = SpellId.init;       // two for the same case
            if (closer && mode == 3)
                row.affects = null;
            if (closer && mode == 4)
                row.min = row.max = 0;
        }
        foreach (ref row; tables.spells)
        {
            if (row.id == elbow && mode == 5)
                row.takesUses = 1;                  // it could be empty itself
            if (row.id == pebble && mode == 6)
                row.cost = 1;
        }
        if (mode)
            assertThrown!RulesException(new Rules(tables), text(mode));
        else
            new Rules(tables);
    }
}
