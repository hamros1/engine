/// Vows as two players see them, on both clients.
module engine.apps.studio.test.vowsonline;

import engine.apps.studio.test.clicks : Table;
import engine.apps.studio.test.talentsonline : choice;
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
                server.unit(other).lockedUntil[] = server.now + fromMs(5000);
                t.run(delay ? 30 : 6);
                assert(t.fight.screen.target.cooldowns.length == 1);
                assert(shown[0].left < harden.cooldownMs * 0.9 / 1000 && shown[0].left > harden.cooldownMs * 0.9 / 1000 - 1);
            }
        }
}

unittest // The connection is lost and comes back. A vow that was sworn is still there, and whoever has fought before gets none.
{
    enum rooted = SpellId(190), open_ = SpellId(191);
    foreach (delay; [false, true])
        foreach (fought; [false, true])
        {
            auto t = new Table(delay);
            t.run(delay ? 20 : 2);
            const server = t.pair.matches.stateOf(t.pair.connections[0].client.welcome.session);
            const vow = vowOf(server, rooted);
            auto row() => t.fight.screen.talents[3];
            t.tap(Key.n);
            if (fought)
            {
                t.tap(Key.tab);
                t.tap(Key.digit1);
            }
            else
                t.click(choice(3, 0));
            t.run(delay ? 60 : 30);
            assert(server.unit(me).hasFought == fought && row.closed == fought && row.decided == !fought);
            assert(server.unit(me).talents == (fought ? null : [vow]));

            t.reconnect();
            assert(server is t.pair.matches.stateOf(t.pair.connections[0].client.welcome.session) && server.unit(me).hasFought == fought);
            assert(row.decided == !fought && row.options[0].chosen == !fought);
            t.tap(Key.n);
            t.click(choice(3, 1));                  // Open Vow
            t.run(delay ? 60 : 30);
            assert(row.options[1].spell == open_.value && !row.options[1].chosen && !row.options[1].planned);
            assert(server.unit(me).talents == (fought ? null : [vow]) && !server.unit(me).planned.length);
            assert(server.unit(me).auras.any!(a => a.spell == rooted) == !fought);
        }
}
