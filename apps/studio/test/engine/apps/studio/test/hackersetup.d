/// The machine body's caster made again: a setup, one great blow and six talents, on the real rows. Worked out by hand: a Force of 5
/// changes nothing, and a Control of 6 makes casts 3% shorter. The melee has a Control of 3: a stun holds it 6% longer.
module engine.apps.studio.test.hackersetup;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.apps.studio.test.talents : with_;
import engine.core.math : length, Vec3;
import engine.core.time : Ticks;
import engine.game.cast_ : cooldownEnds, whyNot;
import engine.game.defs;
import engine.game.events;
import engine.game.powers : gain;
import engine.game.step : Move;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any, count, filter, map, sum;
import std.array : array;
import std.conv : text;

private enum hacker = ClassId(7), melee = ClassId(3), caster = ClassId(4);
private enum one = UnitId(1), two = UnitId(2);
private enum wire = SpellId(116), virus = SpellId(117), overload = SpellId(118), burst = SpellId(119), oil = SpellId(122), field = SpellId(126),
    puppet = SpellId(280), held = SpellId(281), railgun = SpellId(282), worm = SpellId(283), firewall = SpellId(284), camouflage = SpellId(285),
    longWire = SpellId(286);

private bool has(World w, UnitId who, SpellId spell) => w.unit(who).auras.any!(a => a.spell == spell);

private CastFailure why(World w, SpellId spell, UnitId who = one, UnitId whom = two) => whyNot(w, w.unit(who), spell, whom, false);

/// So far apart in the open, looking at each other.
private World apart(World w, float yards)
{
    w.unit(one).body_.position = Vec3(-5, -3, 0);
    w.unit(two).body_.position = Vec3(-5 + yards, -3, 0);
    return w;
}

unittest // Without a Virus there is nothing to take over. With one the body is held for 159 steps, and the Virus is gone.
{
    auto w = apart(duel(hacker, 3, melee), 15);
    assert(why(w, puppet) == CastFailure.nothingToSpend, text(why(w, puppet)));
    play(w, 61, use(one, virus.value));
    assert(why(w, puppet) == CastFailure.none, text(why(w, puppet), w.unit(one).globalCooldownEnds - w.now, w.unit(two).auras));
    play(w, 46, use(one, puppet.value), order(one, Move(Vec3(0, 1, 0), 0)));        // while walking
    assert(!has(w, two, held));
    play(w, 4);
    assert(has(w, two, held) && !has(w, two, virus) && why(w, SpellId(53), two, one) == CastFailure.stunned);
    play(w, 154);
    assert(has(w, two, held));
    play(w, 4);
    assert(!has(w, two, held));
}

unittest // The Virus is taken away in the cast, and nothing happens: that is an answer.
{
    import engine.game.auras : removeAuras;
    auto w = apart(duel(hacker, 3, melee), 15);
    play(w, 61, use(one, virus.value));
    play(w, 20, use(one, puppet.value));
    removeAuras(w, w.unit(two), AuraEnd.removed, (const ref aura) => aura.spell == virus);
    play(w, 40);
    assert(!has(w, two, held));
}

unittest // The whole setup: Virus, Puppet, Virus again and Overload, and it lands while they are still held. 50,000 in the open, twice that on whoever is held.
{
    foreach (holds; [false, true])
    {
        auto w = apart(duel(hacker, 3, melee), 15);
        play(w, 61, use(one, virus.value));
        if (holds)
        {
            play(w, 50, use(one, puppet.value));
            play(w, 60, use(one, virus.value));
        }
        const hits = play(w, 62, use(one, overload.value)).filter!(h => !h.periodic).array;
        assert(has(w, two, held) == holds);
        assert(hits.length == 2 && hits.map!(h => h.amount).sum == (holds ? 100_000 : 50_000), text(hits));
    }
}

unittest // Railgun: the line lies still for 36 steps before the shot. 500 for each point of about 80, which cool during the cast. One step aside is safe.
{
    foreach (aside; [false, true])
    {
        auto w = apart(with_(hacker, railgun), 25);
        w.unit(one).powers[Power.heat].parts = 0;
        assert(why(w, railgun) == CastFailure.notEnoughPower);
        w.unit(one).powers[Power.heat].parts = 80 * powerUnit;
        play(w, 40, use(one, railgun.value));
        assert(w.zones.length == 1);
        if (aside)
            w.unit(two).body_.position.y += 2.5f;
        const left = w.unit(one).powers[Power.heat].whole;
        const hits = play(w, 40);
        assert(hits.length == !aside && !w.unit(one).powers[Power.heat].whole, text(hits));
        assert(aside || hits[0].amount > 500 * (left - 6) && hits[0].amount <= 500 * left + 1, text(left, hits));
    }
}

unittest // Worm: after an Overload they have a new Virus.
{
    auto w = apart(with_(hacker, worm), 15);
    play(w, 61, use(one, virus.value));
    const hits = play(w, 62, use(one, overload.value));
    assert(hits.any!(h => h.spell == burst) && has(w, two, virus));
}

unittest // Firewall: whoever strikes the Field from 20 yards away has the Virus. Without it, not.
{
    foreach (talent; [firewall, worm])
    {
        auto w = apart(with_(hacker, talent, caster), 20);
        play(w, 1, use(one, field.value));
        assert(has(w, one, field));
        play(w, 60, use(two, 65));                 // Shard
        assert(has(w, two, virus) == (talent == firewall), text(talent));
    }
}

unittest // Camouflage: nobody can aim at them for four seconds, and their own ability ends it.
{
    foreach (acts; [false, true])
    {
        auto w = apart(with_(hacker, camouflage, caster), 20);
        assert(why(w, SpellId(65), two, one) == CastFailure.none);
        play(w, 2, use(one, camouflage.value));
        assert(why(w, SpellId(65), two, one) == CastFailure.cannotSee, text(why(w, SpellId(65), two, one)));
        if (acts)
            play(w, 2, use(one, virus.value));
        assert(has(w, one, camouflage) != acts);
        play(w, 240);
        assert(!has(w, one, camouflage) && why(w, SpellId(65), two, one) == CastFailure.none, text(acts, w.unit(one).body_.position, w.unit(two).body_.position, w.zones));
    }
}

unittest // Long Wire: 35 yards instead of 25, and half as fast instead of 70%.
{
    foreach (long_; [false, true])
    {
        auto w = apart(with_(hacker, long_ ? longWire : camouflage, melee), 32);
        w.unit(one).body_.position.x = -16;
        w.unit(two).body_.position.x = 16;
        assert((why(w, wire) == CastFailure.none) == long_, text(why(w, wire)));
        w.unit(two).body_.position.x -= 12;
        play(w, 3, use(one, wire.value));
        const x = w.unit(two).body_.position.x;
        import std.math : PI;
        play(w, 60, order(two, Move(Vec3(-1, 0, 0), PI)));
        const ran = x - w.unit(two).body_.position.x;
        const fast = duel(melee, 1, melee);
        assert(ran > (long_ ? 0.45f : 0.63f) * 7 && ran < (long_ ? 0.62f : 0.9f) * 7, text(long_, ran));
    }
}

unittest // Firewall answers only whoever has no Virus: struck three times in three seconds, its first Virus still bites 3 and 6 s after the first blow.
{
    auto w = apart(with_(hacker, firewall, caster), 20);
    import engine.game.launch : trigger;
    size_t bites;
    play(w, 1, use(one, field.value));
    foreach (blow; 0 .. 6)
    {
        assert(blow > 2 || has(w, one, field));
        if (blow < 3)
            trigger(w, w.unit(two), SpellId(65), one);                 // Shard
        bites += play(w, 78).count!(h => h.spell == virus && h.target == two);
    }
    assert(bites == 2, text(bites));
}

unittest // Camouflage lets go of the Wire: nobody is hurt by somebody unseen.
{
    auto w = apart(with_(hacker, camouflage, melee), 15);
    assert(play(w, 40, use(one, wire.value)).any!(h => h.spell == wire));
    const after = play(w, 120, use(one, camouflage.value));
    assert(has(w, one, camouflage) && !after.any!(h => h.spell == wire), text(after));
}
