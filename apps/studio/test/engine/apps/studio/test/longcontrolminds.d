/// What the computers do with the long controls, on the real rows.
module engine.apps.studio.test.longcontrolminds;

import engine.apps.studio.test.livingweapon : order;
import engine.apps.studio.test.longcontrol : all, has, prison, sides, sleep;
import engine.apps.studio.test.practice : drill;
import engine.game.auras : hasAura;
import engine.game.defs : AuraKind, ClassId, Power, SpellId;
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

/// One step, and nobody of ours may have brought back whoever is lost.
private void quietly(World w, Partner[] minds, string what)
{
    think(w, minds);
    foreach (ref event; w.events)
        event.match!((const AuraRemoved a) { assert(!all[].canFind(a.spell) || a.reason != AuraEnd.broken, text(what, " at ", w.now.number, w.events)); }, (const _) {});
}

unittest // What an ability sets off counts too: Barrage and the shells of an awakened machine, the teeth of a living weapon. The sleeper stands beside the fight.
{
    foreach (class_; [3, 5, 8])
        foreach (seed; 0 .. 3)
        {
            auto w = sides(ClassId(class_), mender, melee, mender);
            w.unit(me).body_.position.x = 3;
            w.unit(other).body_.position.y = -0.5f;
            Partner[] minds = [drill(w, seed, me)];
            foreach (i; 0 .. 30 * 60)
            {
                foreach (ref unit; w.units)
                    unit.health = 400_000;
                if (class_ == 5)        // enough for Barrage, and awake every 5 s
                {
                    gain(w, w.unit(me), Power.heat, 60);
                    if (i % 300 == 0)
                        trigger(w, w.unit(me), SpellId(403), me);
                }
                // By somebody who looks first: nothing is falling, flying or turning there
                if (!has(w, other, sleep) && !w.zones.length && !w.projectiles.length && !hasAura(w, w.unit(me), AuraKind.periodicTrigger))
                {
                    w.unit(other).auras = null;
                    w.unit(other).diminishing = null;
                    trigger(w, w.unit(friend), sleep, other);
                }
                quietly(w, minds, text(class_, " ", seed));
            }
        }
}

unittest // A shot that is on its way would wake them: the hounds of a friend, and what the enemy has just sent into a guard that marks whoever strikes it.
{
    foreach (guarded; [false, true])
        foreach (seed; 0 .. 4)
        {
            auto w = sides(guarded ? ClassId(9) : ClassId(4), melee, ClassId(9), mender);
            Partner[] minds = [drill(w, seed, me)];
            uint left;
            foreach (_; 0 .. 600)
            {
                quietly(w, minds, "before");
                const unit = w.unit(me);
                left = unit.isCasting && all[].canFind(unit.cast_.spell) ? cast(uint)(unit.cast_.ends - w.now).count : 0;
                if (left && left < 12)
                    break;
            }
            assert(left && w.unit(me).cast_.target == other, text(guarded, seed));
            if (guarded)
            {
                trigger(w, w.unit(me), SpellId(133), me);
                trigger(w, w.unit(other), SpellId(414), me);
            }
            else
                trigger(w, w.unit(friend), SpellId(291), other);
            assert(w.projectiles.length);
            foreach (_; 0 .. 400)
                quietly(w, minds, text(guarded, " ", seed));
        }
}

unittest // It goes on although the one it fights has gone, and it never feints with it. And its weapon rests at once beside a sleeper, also in the middle of a cast.
{
    foreach (seed; 0 .. 12)
    {
        auto w = sides(ClassId(4), melee, melee, mender);
        Partner[] minds = [drill(w, seed, me)];
        bool begun;
        for (uint i; i < 600 && !has(w, other, SpellId(471)); ++i)
        {
            think(w, minds);
            if (!begun && w.unit(me).isCasting && w.unit(me).cast_.spell == SpellId(471))
            {
                begun = true;
                w.unit(foe).alive = false;
                w.unit(foe).health = 0;
            }
            assert(!begun || w.unit(me).isCasting || has(w, other, SpellId(471)), text(seed));
        }
        assert(begun);
        w = sides(ClassId(4), melee, melee, mender);
        minds = [drill(w, seed, me)];
        foreach (_; 0 .. 30)
            think(w, minds);
        w.unit(me).cooldowns = null;
        think(w, null, order(me, UseSpell(SpellId(59), foe, 1)));
        if (!w.unit(me).isCasting)
            continue;
        trigger(w, w.unit(friend), sleep, other);
        w.unit(me).attacking = other;
        think(w, minds);
        assert(!w.unit(me).attacking && w.unit(me).isCasting, text(seed));
    }
}

unittest // Only what hurts keeps it from a move. Overgrowth's grab pulls everybody from 8 to 20 yards and wakes nobody: the great blow is not held back for it.
{
    foreach (seed; 0 .. 4)
    {
        auto w = sides(ClassId(3), mender, melee, mender);
        w.unit(other).body_.position.y = 12;
        Partner[] minds = [drill(w, seed, me)];
        gain(w, w.unit(me), Power.strain, 100);
        trigger(w, w.unit(friend), sleep, other);
        bool great;
        foreach (_; 0 .. 7 * 60)        // Sleep lasts 8 s
        {
            foreach (ref unit; w.units)
                unit.health = 400_000;
            quietly(w, minds, text("grab ", seed));
            great |= has(w, me, SpellId(71));
        }
        assert(great && has(w, other, sleep), text(seed));
    }
}
