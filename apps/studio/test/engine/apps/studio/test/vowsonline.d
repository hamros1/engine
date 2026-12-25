/// Vows as two players see them, on both clients.
module engine.apps.studio.test.vowsonline;

import engine.apps.studio.test.clicks : Table;
import engine.apps.studio.test.spiritsheet : at, takeIt, vow;
import engine.apps.studio.test.talentsonline : leafAside;
import engine.apps.studio.test.vows : bind, blood, has, open_, standing, vowOf;
import engine.core.input : Key;
import engine.core.time : fromMs;
import engine.game.defs : SpellId;
import engine.game.unit : Cooldown, UnitId;
import engine.game.world : World;
import engine.uimodel.spirits : CardKind;
import std.algorithm : countUntil, filter, map;
import std.array : array;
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

unittest // In a match the leaf of the spirits shows the vow that one came with, and another one counts from the next match. That survives a lost connection, and the enemy hears nothing of it
{
    foreach (delay; [false, true])
    {
        auto t = new Table(delay);
        t.run(delay ? 20 : 2);
        auto server = serverOf(t);
        bind(server, me, standing);
        auto view() => t.fight.screen.spirits;
        t.run(delay ? 30 : 6);
        t.tap(Key.n);
        assert(t.fight.display.talents.isOpen);             // it hides no fight, whatever was seen last
        t.click(leafAside(2));
        assert(t.fight.display.windows.spirits.isOpen && !t.fight.display.talents.isOpen && view.inMatch);
        const vows = view.cards.filter!(card => card.kind == CardKind.vow).map!(card => card.spell).array;
        const number = cast(int) vows.countUntil(open_.value);
        assert(view.kept[0] == [vowOf(server, standing).value], text(view.kept));
        t.click(vow(number));
        t.click(at(takeIt[0], takeIt[1]));
        t.run(delay ? 60 : 30);
        void waits()
        {
            assert(view.kept[0] == [vowOf(server, open_).value], text(view.kept));
            assert(server.unit(me).talents == [vowOf(server, standing)] && has(server, me, standing) && !has(server, me, open_));
        }
        waits();
        const theirs = t.pair.connections[1].view.world;
        foreach (ref unit; theirs.units)
            assert(!unit.planned.length && !unit.plannedWhole.length);
        t.reconnect();
        waits();
    }
}
