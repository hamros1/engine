/// Vows and Release as two players see them, on both clients.
module engine.apps.studio.test.vowsonline;

import engine.apps.studio.test.clicks : Table;
import engine.apps.studio.test.vows : vowOf;
import engine.core.input : Key;
import engine.core.time : fromMs;
import engine.game.auras : hasAura;
import engine.game.defs : AuraKind, ClassId, SpellId;
import engine.game.talents : choose;
import engine.game.unit : Cooldown, UnitId;
import engine.game.world : World;
import std.algorithm : any, canFind;
import std.conv : text;
import std.math : abs;

private enum me = UnitId(1), other = UnitId(2);

unittest // Whoever is watched learns nothing. The other sees Harden count down under the frame, a tenth shorter.
{
    foreach (delay; [false, true])
        foreach (vow; [191, 194])       // Open and Blood
        {
            auto t = new Table(delay);
            t.run(delay ? 20 : 2);
            auto server = cast(World) t.pair.matches.stateOf(t.pair.connections[0].client.welcome.session);
            choose(server, server.unit(other), vowOf(server, SpellId(vow)));
            t.tap(Key.tab);
            t.run(delay ? 30 : 6);
            assert(t.fight.screen.hasTarget && !t.fight.screen.target.cooldowns.length && !t.fight.screen.player.cooldowns.length);
            const harden = server.rules.spell(SpellId(62));
            server.unit(other).cooldowns ~= Cooldown(harden.id, server.now + fromMs(harden.cooldownMs * 9 / 10));
            t.run(delay ? 30 : 6);
            const shown = t.fight.screen.target.cooldowns;
            assert(shown.length == (vow == 191), text(delay, vow));
            if (vow == 191)
            {
                server.unit(other).cooldowns ~= Cooldown(SpellId(195), server.now + fromMs(60_000));
                server.unit(other).lockedUntil[] = server.now + fromMs(5000);
                t.run(delay ? 30 : 6);
                assert(t.fight.screen.target.cooldowns.length == 1);
                foreach (ref unit; t.pair.connections[0].client.world.units)
                    assert(195 !in unit.cooldowns);
                assert(shown[0].left < harden.cooldownMs * 0.9 / 1000 && shown[0].left > harden.cooldownMs * 0.9 / 1000 - 1);
            }
        }
}

unittest // G at full health does nothing. At half it goes off on both screens, looks like the class, and the button stays dark.
{
    foreach (delay; [false, true])
    {
        auto t = new Table(delay);
        t.run(delay ? 20 : 2);
        auto server = cast(World) t.pair.matches.stateOf(t.pair.connections[0].client.welcome.session);
        t.tap(Key.g);
        t.run(delay ? 30 : 10);
        enum release = SpellId(195);
        bool has() => server.unit(me).auras.any!(a => a.spell == release);
        assert(!has && !t.fight.screen.slots[10].usable);
        server.unit(me).health = server.unit(me).health * 2 / 5;
        t.run(delay ? 30 : 10);
        assert(t.fight.screen.slots[10].usable);
        t.tap(Key.g);
        t.run(delay ? 30 : 10);
        assert(has && !t.fight.screen.slots[10].usable && !t.fight.screen.slots[10].cooldownLeft);
        assert(t.fight.visuals.states.items.any!(s => s.spell == release && s.row.kind.text == "plates"));
        assert(t.fight.screen.talents[3].closed);
    }
}
