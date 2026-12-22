/// One real answer while a committed travel start is newer than the owner's body.
module engine.apps.studio.test.travelpress;

import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.repeated : Bodies;
import engine.apps.studio.test.rows : castSteps, dashStep;
import engine.core.input : Key;
import engine.game.defs : ClassId, Power, SpellId;
import engine.game.events : CastLaunched;
import engine.game.unit : UnitId;
import engine.protocol : Opcode, decode;
import wire = engine.protocol.messages;
import std.conv : text;
import std.math : abs;
import std.sumtype : match;

private enum melee = ClassId(3), caster = ClassId(4);

private void tap(Pair pair, size_t i, Key key)
{
    pair.key(i, key);
    pair.key(i, key, false);
}

unittest // Both directions. Dash ends up to eight yards from the point of release.
{
    auto bodies = Bodies.load();
    foreach (reverse; [false, true])
    foreach (recording; [true, false])
    foreach (inward; [false, true])
    {
        const gap = inward ? 34f : 26f;
        const c = reverse ? 0 : 1;
        const context = text(reverse, inward, recording);
        auto pair = new Pair(true, reverse ? caster : melee, reverse ? melee : caster,
            gap, "free", bodies.sides, 2, reverse, float.nan, -gap / 2, recording);
        auto link = pair.connections[c];
        auto picture = &link.client.world;
        const session = link.client.welcome.session;
        const server = pair.matches.stateOf(session);
        pair.run(5);
        tap(pair, 0, Key.tab);
        tap(pair, 1, Key.tab);
        // Beam ends seven steps after the press of Dash.
        const length = castSteps(link.view.world, link.view.own, SpellId(59));
        pair.run(length < 136 ? 136 - length : 0);
        tap(pair, c, Key.digit3);
        pair.run(length - 7);
        const direction = inward ? Key.w : Key.s;
        pair.key(c, direction);
        tap(pair, c, Key.f);
        pair.key(c, direction, false);
        pair.run(20);
        const now = picture.own.state.body_.position.x;
        const who = UnitId(picture.area.you);
        const actual = server.unit(who).body_.position.x;
        assert(pair.steps == 194 && picture.own.awaitingTravel, context);
        assert(abs(now - gap / 2) < 0.0001 && abs(actual - now - (inward ? -6 : 6) * dashStep(link.view.world)) < 0.0001);
        // The later connection also loses an outgoing packet. At delivery
        // the retreat is already complete and 26 + 8 exceeds 30 + 2 * 1.5.
        const legal = recording || inward;
        const tick = recording ? 201 : 202;
        const power = server.unit(who).powers[Power.growths].whole;
        tap(pair, c, Key.digit1);
        assert(!picture.casts.shown.spell && !picture.casts.shown.globalLeft(link.client.nowMs));
        assert(!pair.windows[c].screen.slots[0].cooldownLeft && picture.casts.canStop);
        uint requests, launches, answers;
        foreach (i; 0 .. 44)
        {
            pair.run(1, (batch) {
                foreach (ref event; batch)
                    if (event.op == Opcode.castSpell)
                    {
                        const m = decode!(wire.CastSpell)(event.body_);
                        assert(pair.steps == (recording ? 201 : 208), text(context, pair.steps));
                        assert(event.session == session && m.request == 3 && m.spell == 65);
                        ++requests;
                    }
            });
            foreach (ref event; server.events)
                event.match!((const CastLaunched e) {
                    if (e.spell == SpellId(65))
                    {
                        assert(e.request == 3 && e.caster == who && server.now.number == tick, text(context, server.now.number));
                        ++launches;
                    }
                }, (const _) {});
            foreach (reply; picture.answers)
                if (reply.request == 3)
                {
                    assert(reply.tick == tick, text(context, reply.tick));
                    assert( reply.result ==
                        (legal ? wire.CastResult.done : wire.CastResult.outOfRange), text(context, reply.result));
                    ++answers;
                }
        }
        assert(requests == 1 && launches == legal && answers == 1 && !picture.own.awaitingTravel, context);
        assert(server.unit(who).powers[Power.growths].whole == power - (legal ? server.rules.spell(SpellId(65)).cost : 0));
    }
}

unittest // Ordinary range veto. No active or pending displacement.
{
    auto pair = new Pair(true, melee, caster, 34, "free", null, 2, false, float.nan, -17);
    tap(pair, 1, Key.tab);
    pair.run(20);
    tap(pair, 1, Key.digit1);
    pair.run(40, (batch) {
        foreach (ref event; batch)
            assert(event.op != Opcode.castSpell);
    });
}
