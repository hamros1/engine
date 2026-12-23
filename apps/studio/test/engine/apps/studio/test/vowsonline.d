/// Vows as two players see them, on both clients.
module engine.apps.studio.test.vowsonline;

import engine.apps.studio.test.clicks : Table;
import engine.apps.studio.test.talentsonline : choice;
import engine.apps.studio.test.vows : bind, blood, has, open_, standing, vowOf;
import engine.core.input : Key;
import engine.core.time : fromMs;
import engine.game.defs : SpellId;
import engine.game.unit : Cooldown, UnitId;
import engine.game.world : World;
import std.conv : text;

private enum me = UnitId(1), other = UnitId(2);

private World serverOf(Table t)
{
    return cast(World) t.pair.matches.stateOf(t.pair.connections[0].client.welcome.session);
}

unittest // Whoever is watched learns nothing. The other sees Harden count down under the frame, a quarter shorter.
{
    foreach (delay; [false, true])
        foreach (vow; [open_, blood])
        {
            auto t = new Table(delay);
            t.run(delay ? 20 : 2);
            auto server = serverOf(t);
            bind(server, other, vow);
            t.tap(Key.tab);
            t.run(delay ? 30 : 6);
            assert(t.fight.screen.hasTarget && !t.fight.screen.target.cooldowns.length && !t.fight.screen.player.cooldowns.length);
            assert(t.fight.screen.target.vows.length == 1 && t.fight.screen.target.vows[0].spell == vow.value && !t.fight.screen.player.vows.length);
            const harden = server.rules.spell(SpellId(62));
            server.unit(other).cooldowns ~= Cooldown(harden.id, server.now + fromMs(harden.cooldownMs * 3 / 4));
            t.run(delay ? 30 : 6);
            const shown = t.fight.screen.target.cooldowns;
            assert(shown.length == (vow == open_), text(delay, vow));
            if (vow == open_)
            {
                server.unit(other).lockedUntil[] = server.now + fromMs(5000);
                t.run(delay ? 30 : 6);
                assert(t.fight.screen.target.cooldowns.length == 1);
                assert(shown[0].left < harden.cooldownMs * 0.75 / 1000 && shown[0].left > harden.cooldownMs * 0.75 / 1000 - 1);
            }
        }
}

unittest // In a match the window shows the vow that one came with, and another one is marked for the next match. That survives a lost connection, and the enemy hears nothing of it.
{
    foreach (delay; [false, true])
    {
        auto t = new Table(delay);
        t.run(delay ? 20 : 2);
        auto server = serverOf(t);
        bind(server, me, standing);
        auto row() => t.fight.screen.talents[3];
        t.tap(Key.n);
        t.run(delay ? 30 : 6);
        assert(row.isVow && row.inMatch && row.options.length == 5 && row.options[0].spell == standing.value && row.options[0].chosen);
        t.click(choice(3, 1));                      // Open
        t.run(delay ? 60 : 30);
        void waits()
        {
            assert(row.options[1].spell == open_.value && row.options[1].planned && !row.options[1].chosen && row.options[0].chosen);
            assert(server.unit(me).talents == [vowOf(server, standing)] && server.unit(me).planned == [vowOf(server, open_)]);
            assert(has(server, me, standing) && !has(server, me, open_));
        }
        waits();
        const theirs = t.pair.connections[1].view.world;
        foreach (ref unit; theirs.units)
            assert(!unit.planned.length);
        t.reconnect();
        waits();
        t.tap(Key.n);
        t.click(choice(3, 0));                      // the old one after all
        t.run(delay ? 60 : 30);
        assert(row.options[0].chosen && !row.options[1].planned && !server.unit(me).planned.length);
    }
}
