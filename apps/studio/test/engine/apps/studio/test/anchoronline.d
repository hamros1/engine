/// Lunge at nobody with Anchor, as its player sees it before the server answers, and as the other sees it.
module engine.apps.studio.test.anchoronline;

import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.repeated : Bodies;
import engine.core.input : Key;
import engine.game.auras : addPassive;
import engine.game.defs;
import engine.game.rules : Rules;
import engine.game.unit : UnitId;
import engine.game.uses : stored;
import engine.game.world : World;
import std.conv : text;
import std.math : abs;

unittest // The wire's direction goes along with the press, the path is predicted at once, and nobody is put back.
{
    enum melee = ClassId(3), caster = ClassId(4), anchor = SpellId(443), lunge = SpellId(68);
    auto bodies = Bodies.load();
    foreach (extended; [false, true])
        foreach (delay; [false, true])
        {
            auto pair = new Pair(delay, melee, caster, 10, "free", bodies.sides);
            auto link = pair.connections[0];
            auto server = cast(World) pair.matches.stateOf(link.client.welcome.session);
            const me = UnitId(link.client.world.area.you);
            if (extended)       // no offer gives it yet, so both sides hear of it here as they would of a passive of the class
            {
                addPassive(server.rules, server.unit(me), anchor, server.lastAuraId);
                foreach (world; [server, link.view.world])
                    if (world.rules.tables.classSpells[$ - 1].spell != anchor)
                        (cast(Rules) world.rules).tables.classSpells ~= ClassSpellDef(0, melee, anchor, 1);
                pair.run(1);
            }
            pair.key(0, Key.w);         // from the start the wall is further away than 25 yards
            pair.run(90);
            pair.key(0, Key.w, false);
            pair.run(20);
            const from = link.client.world.own.state.body_.position;
            pair.key(0, Key.digit7);
            pair.key(0, Key.digit7, false);
            pair.run(3);
            const flying = link.client.world.own.state.body_;
            assert((flying.travel.remaining > 0) == extended, text(extended, delay));
            if (extended)
                assert(flying.travel.velocity.x > 44.9f && flying.position.x > from.x + 1);
            pair.run(100);
            const end = server.unit(me).body_.position;
            assert((abs(end.x - from.x) > 1) == extended, text(end.x, " ", from.x));
            assert(abs(link.client.world.own.state.body_.position.x - end.x) < 0.001f && !link.client.world.own.movementUncertain);
            assert(stored(server.unit(me), server.rules.spell(lunge)).count == !extended);
            auto observer = pair.connections[1];
            assert(abs(observer.view.world.unit(observer.view.local(cast(ushort) me.value)).body_.position.x - end.x) <= 0.032f);
        }
}
