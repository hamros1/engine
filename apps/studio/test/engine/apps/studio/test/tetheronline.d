/// The tether, The Hunt and Break Free as two players see them, with and without a delay.
module engine.apps.studio.test.tetheronline;

import engine.apps.studio.test.clicks : Table, unit;
import engine.core.input : Key;
import engine.core.math : length;
import engine.game.auras : hasAura;
import engine.game.defs : AuraKind, SpellId, TalentId;
import engine.game.unit : UnitId;
import std.algorithm : any, equal, filter, map;
import std.conv : text;
import std.math : abs;

private enum me = UnitId(1), other = UnitId(2);

private void press(Table t, size_t window, Key key)
{
    t.pair.key(window, key);
    t.pair.key(window, key, false);
}

/// Everybody sees both where the server has them.
private void agree(Table t)
{
    const server = t.pair.matches.stateOf(t.pair.connections[0].client.welcome.session);
    foreach (link; t.pair.connections)
    {
        assert(!link.client.world.own.movementUncertain);
        foreach (ref truth; server.units)
        {
            const seen = link.view.world.unit(link.view.local(cast(ushort) truth.id.value));
            assert(length(seen.body_.position - truth.body_.position) < 0.04f, text(seen.body_.position, truth.body_.position));
            // An opponent's passives are not told, only talents.
            assert(seen.auras.map!(a => a.spell).filter!(id => !server.rules.isPassive(id)).equal(
                truth.auras.map!(a => a.spell).filter!(id => !server.rules.isPassive(id))));
        }
    }
}

unittest // The caster ties and leaps away. Both see the tendril come and tear, and the damage once.
{
    foreach (delay; [false, true])
    {
        auto t = new Table(delay);
        t.run(delay ? 20 : 2);
        const server = t.pair.matches.stateOf(t.pair.connections[0].client.welcome.session);
        press(t, 0, Key.tab);
        press(t, 0, Key.digit0);
        t.run(30);
        agree(t);
        foreach (link; t.pair.connections)
            assert(link.view.world.unit(link.view.local(cast(ushort) other.value)).auras.any!(a => a.spell == SpellId(89)));
        const health = server.unit(other).health;
        press(t, 0, Key.digit7);
        t.run(60);
        agree(t);
        assert(!server.unit(other).auras.any!(a => a.spell == SpellId(89)));
        assert(health - server.unit(other).health >= 1500);
    }
}

unittest // Pinned, then free: the button works in the stun, and the caster flies back on both screens.
{
    foreach (delay; [false, true])
    {
        auto t = new Table(delay, 5, turned: true);
        t.run(delay ? 20 : 2);
        const server = t.pair.matches.stateOf(t.pair.connections[0].client.welcome.session);
        assert(!t.fight.screen.slots[8].glows);
        press(t, 1, Key.tab);
        press(t, 1, Key.digit5);
        t.run(delay ? 30 : 8);
        assert(hasAura(server, server.unit(me), AuraKind.stun) && t.fight.screen.slots[8].glows);
        const at = server.unit(other).body_.position.x;
        press(t, 0, Key.digit9);
        t.run(delay ? 60 : 30);
        assert(!hasAura(server, server.unit(me), AuraKind.stun) && !t.fight.screen.slots[8].glows);
        assert(abs(server.unit(other).body_.position.x - at - 8) < 0.01f);
        agree(t);
    }
}
