/// What the computer does one after the other, on the real rows: Pin, Swallow and Open Core of the living weapon's caster.
module engine.apps.studio.test.combominds;

import engine.apps.studio.test.livingweapon : duel;
import engine.apps.studio.test.longcontrol : sides;
import engine.apps.studio.test.practice : drill;
import engine.core.math : Vec3;
import engine.game.defs : ClassId, Power, SpellId;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.partner : Partner;
import engine.game.step : Command, step;
import engine.game.unit : powerUnit, UnitId;
import engine.game.world : World;
import std.algorithm : any, canFind, countUntil, filter;
import std.array : array;
import std.conv : text;
import std.sumtype : match;

private enum caster = ClassId(4), melee = ClassId(3);
private enum me = UnitId(1), foe = UnitId(2), nearer = UnitId(3), further = UnitId(4);
private enum infest = SpellId(58), pin = SpellId(61), core = SpellId(72), swallow = SpellId(471), camouflage = SpellId(285);

private struct Seen
{
    SpellId[] launched;
    uint cores;                 /// how often Open Core has hit
    bool stopped;
}

/// The caster thinks and has all its Strain at first. The enemy only stands there and does not fall.
private Seen fight(World w, ref Partner mind, uint steps, scope void delegate() each = null)
{
    Seen seen;
    foreach (_; 0 .. steps)
    {
        w.unit(foe).health = 400_000;
        w.unit(foe).body_.position.x = 9;
        if (each)
            each();
        step(w, mind.think(w, me, foe).dup);
        foreach (ref event; w.events)
            event.match!((const CastLaunched done) { if (done.caster == me) seen.launched ~= done.spell; },
                (const CastStopped cast_) { seen.stopped |= cast_.caster == me && cast_.spell == core; },
                (const Damaged blow) { seen.cores += blow.source == me && blow.spell == core; }, (const _) {});
    }
    return seen;
}

private World full(out Partner mind, ulong seed)
{
    auto w = duel(caster, seed, melee);
    mind = drill(w, seed, me);
    w.unit(me).powers[Power.strain].parts = 100 * powerUnit;
    return w;
}

unittest // With all its Strain it goes through the three without anything between them, and the line hits whoever is still held. 0.7, 1.5 and 3.2 s, each a little faster by its haste, are over well within 8
{
    foreach (seed; 1 .. 9)
    {
        Partner mind;
        auto w = full(mind, seed);
        const seen = fight(w, mind, 8 * 60);
        const first = seen.launched.countUntil(pin);
        assert(first >= 0 && seen.launched.length >= first + 3 && seen.launched[first .. first + 3] == [pin, swallow, core], text(seed, " ", seen.launched));
        assert(!seen.launched[0 .. first].canFind(infest) && seen.cores == 1, text(seed, " ", seen));
    }
}

unittest // Infest would tear the mouth open. While it is on the enemy nothing of the three comes, and no new Infest, and soon after it the first does
{
    foreach (seed; 1 .. 9)
    {
        Partner mind;
        auto w = full(mind, seed);
        trigger(w, w.unit(me), infest, foe);
        uint lasts;
        const seen = fight(w, mind, 30 * 60, {
            if (!w.unit(foe).auras.any!(aura => aura.spell == infest))
                return;
            ++lasts;
            assert(!w.unit(foe).auras.any!(aura => aura.spell == pin || aura.spell == swallow));
        });
        const three = seen.launched.filter!(spell => [infest, pin, swallow, core].canFind(spell)).array;
        assert(lasts > 600 && three.length >= 3 && three[0 .. 3] == [pin, swallow, core] && seen.cores, text(seed, " ", lasts, " ", three, seen.cores));
    }
}

unittest // Whoever gets loose in time would step off the line. The caster sees it 0.3 s later and breaks off, and the Strain is still there
{
    Partner mind;
    auto w = full(mind, 5);
    uint casts;
    const seen = fight(w, mind, 5 * 60, {
        if (w.unit(me).cast_.spell == core && ++casts == 20)
            w.unit(foe).auras = w.unit(foe).auras.filter!(aura => aura.spell != swallow).array;
    });
    assert(casts >= 20 + 18 && casts <= 20 + 20 && seen.stopped && !seen.launched.canFind(core) && !seen.cores, text(casts, " ", seen));
    assert(w.unit(me).powers[Power.strain].whole == 100);
}

unittest // The enemy vanishes after Pin, or after Swallow, and stays unseen. Another one stands beside: the caster goes for that one at once, and does not wait for the first
{
    foreach (after; [pin, swallow])
    {
        auto w = sides(caster, melee, melee, melee);
        w.unit(UnitId(2)).health = 0;                       // no friend
        w.unit(UnitId(2)).alive = false;
        w.unit(nearer).body_.position = Vec3(2, -3, 0);
        w.unit(further).body_.position = Vec3(5, 3, 0);
        auto mind = drill(w, 3, me);
        w.unit(me).powers[Power.strain].parts = 100 * powerUnit;
        uint hidden, answered;
        foreach (_; 0 .. 12 * 60)
        {
            foreach (id; [me, nearer, further])
                w.unit(id).health = 400_000;
            if (hidden && ++hidden % 60 == 2)
                trigger(w, w.unit(nearer), camouflage, nearer);
            step(w, mind.think(w, me).dup);
            foreach (ref event; w.events)
                event.match!((const CastLaunched done) {
                    if (done.caster != me)
                        return;
                    if (done.spell == after && !hidden)
                    {
                        assert(done.target == nearer);
                        hidden = 1;
                    }
                    else if (hidden && done.target == further && !answered)
                        answered = hidden;
                }, (const _) {});
        }
        assert(hidden > 6 * 60 && answered && answered <= 3 * 60, text(after, " ", hidden, " ", answered));
    }
}
