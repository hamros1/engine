/// Techniques through the server, with and without delay: chosen in the village and kept, a body that is led, and a friend who stands up again.
module engine.apps.studio.test.techniquesonline;

import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.yard : seekBoth, Yard;
import engine.core.input : Key;
import engine.core.math : length;
import engine.game.auras : addPassive;
import engine.game.defs;
import engine.game.launch : trigger;
import engine.game.powers : gain;
import engine.game.rules : Rules;
import engine.game.unit : Unit, UnitId;
import engine.game.world : World;
import std.algorithm : any, find;
import std.conv : text;

private enum melee = ClassId(3), hacker = ClassId(7), healer = ClassId(11);

private TalentId talentOf(const Rules rules, ClassId class_, SpellId spell)
{
    foreach (ref talent; rules.tables.talents)
        if (talent.class_ == class_ && talent.spell == spell)
            return talent.id;
    assert(0);
}

unittest // Chosen in the village it counts at once, is saved beside the vow, and is there in the match. The row says so, and the enemy sees the mark.
{
    enum strings = SpellId(431), plain = SpellId(445);
    foreach (slow; [false, true])
    {
        auto pair = new Pair(slow, hacker, melee, 10, "free", yard: Yard.empty);
        const wait = slow ? 40 : 6;
        World world() => cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);
        ref Unit of(ClassId class_) => world.units.find!(unit => unit.class_ == class_ && !unit.gone)[0];
        const(TalentId)[] kept() => __traits(getMember, pair.matches, "characters").of('A').kept;
        pair.run(wait);
        auto row() => pair.windows[0].screen.talents[$ - 2];
        assert(row.isKept && !row.isVow && row.options.length == 2 && row.options[0].spell == plain.value && row.options[0].chosen && !row.options[1].chosen);
        const id = talentOf(world.rules, hacker, strings);
        pair.connections[0].swear(id);
        pair.run(wait);
        assert(of(hacker).talents == [id] && kept == [id] && row.options[1].chosen && !row.options[0].chosen);
        seekBoth(pair);
        pair.run(60);
        assert(pair.matches.count == 1 && of(hacker).talents == [id] && of(hacker).auras.any!(aura => aura.spell == strings));
        assert(row.inMatch && row.options[1].chosen);
        assert(pair.connections[1].view.world.units.any!(unit => unit.class_ == hacker && unit.auras.any!(aura => aura.spell == strings)));
    }
}

/// Who has this in a match from now on. Everybody hears of it as if they had just come.
private void give(Pair pair, World server, UnitId who, SpellId technique)
{
    auto unit = &server.unit(who);
    unit.talents ~= talentOf(server.rules, unit.class_, technique);
    addPassive(server.rules, *unit, technique, server.lastAuraId);
    foreach (i; 0 .. pair.connections.length)
        pair.reconnect(i);
}

unittest // Whoever is led is at the same place for the server and for both players, and their own keys move nobody.
{
    foreach (delay; [false, true])
    {
        auto pair = new Pair(delay, hacker, melee, 12, "free", battleSeed: 3);
        const wait = delay ? 30 : 4;
        pair.run(wait);
        auto server = cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);
        const mine = UnitId(pair.connections[0].client.world.area.you), him = UnitId(pair.connections[1].client.world.area.you);
        give(pair, server, mine, SpellId(431));
        pair.run(2 * wait);
        trigger(server, server.unit(mine), SpellId(433), him);
        pair.run(wait);
        const from = server.unit(him).body_.position, stood = server.unit(mine).body_.position;
        pair.key(1, Key.w);             // towards the one who leads
        pair.key(0, Key.w);
        pair.run(60);
        const now = server.unit(him).body_.position, went = server.unit(mine).body_.position - stood;
        assert(length(went) > 3 && length(now - from - went) < 1.5f, text(delay, " ", now - from, " ", went));
        pair.key(0, Key.w, false);
        pair.key(1, Key.w, false);
        pair.run(120 + 2 * wait);
        foreach (ref one; pair.connections)
        {
            const seen = one.view.world.unit(one.view.local(cast(ushort) him.value)).body_.position;
            assert(length(seen - server.unit(him).body_.position) < 0.1f, text(delay, seen, server.unit(him).body_.position));
        }
        assert(!pair.connections[1].client.world.own.movementUncertain);
    }
}

unittest // A friend has fallen. The key finds them, they stand up in every window, and whoever was raised can walk.
{
    foreach (delay; [false, true])
    {
        auto pair = new Pair(delay, healer, melee, 15, "free", others: [melee, melee], battleSeed: 3);
        const wait = delay ? 30 : 4;
        pair.run(wait);
        auto server = cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);
        const mine = UnitId(pair.connections[0].client.world.area.you);
        UnitId pal;
        foreach (ref unit; server.units)
            if (unit.id != mine && unit.side == server.unit(mine).side)
                pal = unit.id;
        give(pair, server, mine, SpellId(438));
        pair.run(2 * wait);
        gain(server, server.unit(mine), Power.spite, 100);
        server.unit(pal).health = 0;
        server.unit(pal).alive = false;
        pair.run(2 * wait);
        foreach (ref one; pair.connections)
            assert(!one.view.world.unit(pal).alive);
        pair.key(0, Key.digit8);
        pair.key(0, Key.digit8, false);
        pair.run(75 + 3 * wait);
        const now = server.unit(pal);
        assert(now.alive && now.health >= cast(int) now.stat(Stat.maxHealth) * 0.4 - 1, text(delay, now.alive, now.health));
        foreach (ref one; pair.connections)
            assert(one.view.world.unit(pal).alive && one.view.world.unit(pal).health == now.health, text(delay, one.view.world.unit(pal).health));
        assert(pair.windows[0].screen.player.health == server.unit(mine).health && server.unit(mine).health <= cast(int) server.unit(mine).stat(Stat.maxHealth) / 9);
    }
}
