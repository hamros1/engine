/// What the computers do with the long controls, on the real rows.
module engine.apps.studio.test.longcontrolminds;

import engine.apps.studio.test.livingweapon : order;
import engine.apps.studio.test.longcontrol : all, has, prison, sides, sleep;
import engine.apps.studio.test.practice : drill;
import engine.game.auras : hasAura;
import engine.game.defs : AuraKind, ClassId, Power;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.partner : Partner;
import engine.game.powers : gain;
import engine.game.step : Command, step, UseSpell;
import engine.game.unit : UnitId;
import engine.game.world : World;
import std.algorithm : canFind;
import std.conv : text;
import std.sumtype : match;

private enum me = UnitId(1), friend = UnitId(2), foe = UnitId(3), other = UnitId(4);
private enum melee = ClassId(3), mender = ClassId(11);

/// The two of my side think, and the enemies only stand there.
private void think(World w, Partner[] minds, Command[] more...)
{
    foreach (i, ref mind; minds)
        more ~= mind.think(w, UnitId(cast(uint) i + 1), foe);
    step(w, more);
}

unittest // Each of the seven takes the one out whom nobody attacks, never the one they fight, and neither of the two brings them back: it lasts its whole time.
{
    foreach (class_; [4, 6, 7, 9, 10, 11, 12])
        foreach (seed; 0 .. 4)
        {
            auto w = sides(ClassId(class_), melee, melee, mender);
            w.unit(other).body_.position.y = 8;     // a healer keeps away from the fight, 11 yards here: beside it the blows for everybody around would wake them
            Partner[] minds = [drill(w, seed, me), drill(w, seed + 9, friend)];
            uint held, ended;
            foreach (_; 0 .. 40 * 60)
            {
                foreach (ref unit; w.units)
                    unit.health = 400_000;
                think(w, minds);
                foreach (ref event; w.events)
                    event.match!((const AuraApplied a) {
                        if (all[].canFind(a.spell))
                        {
                            assert(a.target == other, text(class_, " ", seed));
                            ++held;
                        }
                    }, (const AuraRemoved a) {
                        if (all[].canFind(a.spell))
                        {
                            assert(a.reason == AuraEnd.expired, text(class_, " ", seed, " ", a.reason, " at ", w.now.number));
                            ++ended;
                        }
                    }, (const _) {});
            }
            assert(held && ended, text(class_, " ", seed, " ", held, " ", ended));
        }
}

unittest // Alone against one nobody uses it: there is nobody else.
{
    auto w = sides(ClassId(9), melee, melee, mender);
    w.unit(friend).health = w.unit(other).health = 0;
    w.unit(friend).alive = w.unit(other).alive = false;
    auto mind = drill(w, 5, me);
    foreach (_; 0 .. 20 * 60)
    {
        w.unit(me).health = w.unit(foe).health = 400_000;
        think(w, [mind]);
        assert(!has(w, foe, sleep));
    }
}

unittest // A computer that heals takes it off a friend, but not before it can have seen it.
{
    foreach (spell; all)
    {
        auto w = sides(mender, melee);
        auto mind = drill(w, 5, me);
        think(w, [mind]);
        trigger(w, w.unit(foe), spell, friend);
        uint after;
        for (; w.unit(friend).auras.canFind!(a => a.spell == spell) && after < 200; ++after)
            think(w, [mind]);
        assert(after >= 12 && after < 120, text(spell, " ", after));
    }
}

unittest // Whoever has something at once against a cast stops one that would take a friend out, though they fight somebody else. Not before they can have seen it.
{
    foreach (class_; [4, 6, 9])      // Pin, Pin and Silence are at once and reach that far
    {
        uint stopped;                // 0.3 s to react are 18 steps. The cast begins at eight different times
        foreach (seed; 0 .. 8)
        {
            auto w = sides(ClassId(class_), melee, melee, ClassId(9));
            auto mind = drill(w, seed, me);
            foreach (_; 0 .. 1 + seed * 25)
                think(w, [mind]);
            think(w, [mind], order(other, UseSpell(sleep, friend, 1)));
            if (!w.unit(other).isCasting)       // it was stunned before
                continue;
            bool ends;
            foreach (i; 0 .. 100)
            {
                if (i == 18)        // only the answer is in question here: it is free, ready and can be paid
                {
                    w.unit(me).cooldowns = null;
                    w.unit(me).cast_ = typeof(w.unit(me).cast_).init;
                    w.unit(me).globalCooldownEnds = w.now;
                    gain(w, w.unit(me), Power.growths, 4);
                }
                const casts = w.unit(other).isCasting;
                think(w, [mind]);
                foreach (ref event; w.events)       // what was under way before is no answer
                    event.match!((const CastLaunched c) { ends |= casts && i >= 17 && c.caster == me && c.target == other && !w.rules.spell(c.spell).castMs; }, (const _) {});
                assert(!casts || i >= 17 || !w.events.canFind!(e => e.match!((const CastLaunched c) => c.caster == me && c.target == other && !w.rules.spell(c.spell).castMs, (const _) => false)),
                    text(class_, " ", i));
            }
            assert(!ends || !has(w, friend, sleep), text(class_, " ", seed));
            stopped += ends;
        }
        assert(stopped >= 4, text(class_, " ", stopped));
    }
}
