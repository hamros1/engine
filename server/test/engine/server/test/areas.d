/// What players are told, with the real spells.
module engine.server.test.areas;

import engine.core.flags : Flags;
import engine.core.random : Random;
import engine.core.time : fromMs, Tick, Ticks;
import engine.game.defs;
import engine.game.events : AuraEnd;
import engine.game.rules : Rules;
import engine.game.unit : Aura, UnitId, unitId;
import engine.protocol;
import engine.server.area : Area;
import engine.server.auraplaces : AuraPlaces;
import engine.server.test.support;
import std.algorithm : all, any, canFind, filter, map, max;
import std.array : array;
import std.math : abs;

unittest // nothing begins before both are there; then each is shown the other
{
    auto area = duel(withoutLuck, mage, rogue, 20);
    Client one, other;
    area.enter(first);
    run(area, one, other, 100);
    assert(one.log == ["EnterArea", "MatchState", "SpawnUnit"] && area.now == 0);
    assert(one.area.you == 1 && one.area.matchId == 7 && one.area.rules == 8 && one.match.phase == MatchPhase.waiting);
    assert(one.units[1].spawned.name == "Erna" && one.units[1].spawned.powerKind == PowerKind.mana && one.units[1].spawned.level == 80);
    area.enter(second);
    one.forget();
    run(area, one, other, 50);
    assert(one.log == ["SpawnUnit", "MatchState"] && one.match.phase == MatchPhase.running);
    assert(one.match.secondsLeft == 1500 && one.match.winner == 255 && one.match.deaths == [0, 0]);
    const rogueSeen = one.units[2].spawned;
    assert(rogueSeen.name == "Bo" && rogueSeen.side == 1 && rogueSeen.powerKind == PowerKind.energy && rogueSeen.power == 100);
    // the origin is 1024 yards before the first one, so 20 yards further are 1044 x 32
    assert(one.snapshot.tick == 3 && one.snapshot.movers.length == 1 && one.units[2].position == [33_408, 32_768, 32_768]);
}

unittest // a cast: an answer for the caster, a bar for both, and the hit
{
    auto area = duel(withoutLuck, mage, rogue, 20);
    Client one, other;
    area.enter(first);
    area.enter(second);
    run(area, one, other, 50);
    one.forget();
    other.forget();
    area.receive(first, CastSpell(1, spell("frostbolt"), 2, 0));
    area.receive(first, CastSpell(1, spell("frostbolt"), 2, 0));        // the same number is the same press
    run(area, one, other, 20);
    assert(one.answers.length == 1 && one.answers[0].request == 1 && one.answers[0].result == CastResult.done && one.answers[0].globalMs > 900);
    assert(other.answers.length == 0 && other.started.length == 1 && other.started == one.started);
    const castMs = one.started[0].castMs;
    run(area, one, other, castMs + 1000);
    assert(one.ended.length == 1 && one.ended[0].how == CastEnd.launched && one.answers.length == 1);
    assert(one.procs.length && one.procs == other.procs && one.procs[0].caster == 1);
    assert(one.ended[0].tick - one.started[0].tick == fromMs(castMs).count);
    assert(one.hits == other.hits && one.hits[0].amount > 0 && one.hits[0].source == 1 && !one.hits[0].flags.has(HitFlag.triggered));
    assert(one.hits[1 .. $].all!(hit => hit.flags.has(HitFlag.triggered) && hit.amount == 0));       // a talent that puts its own aura there
    assert(other.units[2].vitals.health == other.units[2].spawned.maxHealth - one.hits[0].amount);
    assert(other.units[2].auras.byValue.any!(aura => aura.spell == spell("frostbolt") && aura.durationMs > 0));
}

unittest // refusals, the queue, and a press that another one replaces
{
    auto area = duel(withoutLuck, mage, rogue, 60);
    Client one, other;
    area.enter(first);
    area.enter(second);
    run(area, one, other, 50);
    area.receive(first, CastSpell(1, spell("frostbolt"), 2, 0));
    area.receive(first, CastSpell(2, 999_999, 2, 0));
    run(area, one, other, 20);
    assert(one.answers.map!(a => a.result).array == [CastResult.outOfRange, CastResult.unknownSpell]);

    const instant = spell("ice_barrier");
    area.receive(first, CastSpell(3, instant, 0, 0));
    run(area, one, other, 20);
    assert(one.answers[2].result == CastResult.done && one.answers[2].cooldownMs > 20_000);
    one.forget();
    run(area, one, other, 900);        // the global cooldown has less than 400 ms left
    area.receive(first, CastSpell(4, spell("frost_nova"), 0, 0));
    area.receive(first, CastSpell(5, spell("ice_lance"), 2, 0));        // too far away as well, but first it waits
    run(area, one, other, 20);
    assert(one.answers.length == 1 && one.answers[0].request == 4 && one.answers[0].result == CastResult.dropped);
    run(area, one, other, 600);
    assert(one.answers.length == 2 && one.answers[1].request == 5 && one.answers[1].result == CastResult.outOfRange);
}

unittest // a kick stops the cast, takes the global cooldown back, and locks every spell of the school
{
    auto area = duel(withoutLuck, mage, rogue, 3);
    Client one, other;
    area.enter(first);
    area.enter(second);
    run(area, one, other, 50);
    area.receive(first, CastSpell(1, spell("frostbolt"), 2, 0));
    run(area, one, other, 200);
    one.forget();
    area.receive(second, CastSpell(1, spell("kick"), 1, 0));
    run(area, one, other, 20);
    assert(one.ended.filter!(e => e.caster == 1).array == [CastEnded(one.ended[0].tick, 1, spell("frostbolt"), 0, CastEnd.interrupted, 2)]);
    const locked = one.cooldowns[spell("frostbolt")];
    assert(locked > 4900 && locked <= 5000 && one.cooldowns[spell("ice_lance")] == locked);
    assert(one.cooldowns.get(spell("fire_blast"), 0) == 0);
    area.receive(first, CastSpell(2, spell("ice_lance"), 2, 0));
    run(area, one, other, 20);
    assert(one.answers[$ - 1].result == CastResult.lockedOut && one.answers[$ - 1].globalMs == 0);
}

unittest // whoever is stealthed is taken away, no message betrays them, and their first blow has an owner
{
    auto area = duel(withoutLuck, mage, rogue, 20, true);
    Client one, other;
    area.enter(first);
    area.enter(second);
    run(area, one, other, 50);
    assert(2 in one.units);
    one.forget();
    area.receive(second, CastSpell(1, spell("stealth"), 0, 0));
    run(area, one, other, 100);
    assert(one.removed.length == 1 && one.removed[0].why == RemoveReason.hidden && 2 !in one.units && one.snapshot.movers.length == 0);
    assert(one.ended.length == 1);                                      // the last that is seen of them
    assert(1 in other.units && other.units[2].auras.length == 1);       // they see everything
    one.forget();
    area.receive(first, CastSpell(1, spell("frostbolt"), 2, 0));
    run(area, one, other, 100);
    assert(one.answers[0].result == CastResult.cannotSee && one.log == ["CastAnswer"]);
}

unittest // a hit pushes a cast back, but never beyond its full length. The first comes after about 0.1 s and gives only that
{
    auto tables = withoutLuck;
    foreach (ref effect; tables.effects)
        if (effect.property == SpellProperty.pushback)
            effect.min = effect.max = 0;                                // without the talent
    auto area = duel(tables, mage, rogue, 3);
    Client one, other;
    area.enter(first);
    area.enter(second);
    run(area, one, other, 50);
    area.receive(first, CastSpell(1, spell("frostbolt"), 2, 0));
    run(area, one, other, 100);
    area.receive(second, SetAttack(1));
    run(area, one, other, 6000);
    assert(one.delayed.length && one.delayed == other.delayed && one.delayed[0].ms <= 120);
    uint sum;
    foreach (delay; one.delayed)
        sum += delay.ms;
    const took = one.ended.filter!(e => e.caster == 1).front.tick - one.started[0].tick;
    assert(abs(took - (fromMs(one.started[0].castMs).count + sum * 60 / 1000.0)) <= 2);
}

unittest // movement: the numbers of the inputs come back, and the unit goes where they say
{
    auto area = duel(withoutLuck, mage, rogue, 60);
    Client one, other;
    area.enter(first);
    area.enter(second);
    const ahead = Input(Flags!MoveButton(MoveButton.forward), 0, 0);
    foreach (uint number; 1 .. 61)
    {
        Input[] inputs;
        foreach (_; 0 .. number < 6 ? number : 6)
            inputs ~= ahead;
        area.receive(first, MoveInput(number, 0, inputs));
        run(area, one, other, 16);
    }
    assert(one.snapshot.lastInput >= 57 && one.snapshot.lastInput <= 60);
    assert(abs(one.snapshot.self.position[0] - one.snapshot.lastInput * 7.0 / 60) < 0.3);       // 7 yards a second
    assert(abs(other.units[1].position[0] / 32.0 - 1024 - one.snapshot.self.position[0]) < 0.02);
    assert(one.snapshot.self.flags.has(MoverFlag.alive) && one.snapshot.self.forwardSpeed == 1);
}

unittest // whoever comes back is told everything again
{
    auto area = duel(withoutLuck, mage, rogue, 20);
    Client one, other;
    area.enter(first);
    area.enter(second);
    run(area, one, other, 50);
    area.receive(first, CastSpell(9, spell("ice_barrier"), 0, 0));
    run(area, one, other, 50);
    area.leave(first);
    run(area, one, other, 1500);
    Client again;
    area.enter(first);
    run(area, again, other, 50);
    assert(again.units.length == 2 && again.units[1].auras.length == 1 && again.match.phase == MatchPhase.running);
    assert(again.cooldowns[spell("ice_barrier")] > 20_000);
    area.receive(first, CastSpell(1, spell("frostbolt"), 2, 0));        // the numbers begin again
    run(area, again, other, 50);
    assert(again.answers.length == 1 && again.answers[0].result == CastResult.done);
}

unittest // a number that names nobody is nobody, also for a spell that asks for no target
{
    auto area = duel(withoutLuck, mage, rogue, 20);
    Client one, other;
    area.enter(first);
    area.enter(second);
    run(area, one, other, 50);
    area.receive(first, SetTarget(99));
    area.receive(first, SetAttack(99));
    area.receive(first, CastSpell(1, spell("ice_barrier"), 99, 0));
    run(area, one, other, 1500);
    area.receive(first, CastSpell(2, spell("ice_lance"), 99, 0));
    run(area, one, other, 50);
    assert(one.answers.map!(a => a.result).array == [CastResult.done, CastResult.noTarget]);
    assert(one.ended.length == 1 && one.ended[0].target == 0 && !area.state.unit(first).attacking);
}

unittest // an aura is told with the place of its caster, whichever life has it. 2 + 65,536 is still 2 on the wire
{
    AuraPlaces places;
    const Aura aura = {id: 1, spell: SpellId(spell("frostbolt")), caster: unitId(2, 1), ends: Tick(60), length: Ticks(60)};
    const news = places.follow(new Rules(baseline), [aura], Tick(0), (spell, caster) => AuraEnd.removed);
    assert(news.length == 1 && news[0].caster == 2 && places.all(Tick(0))[0].caster == 2);
}

/// Somebody who presses anything and runs about.
private void fumble(Area area, UnitId who, UnitId enemy, const uint[] spells, ref Random random, ref uint request, uint number)
{
    Flags!MoveButton buttons;
    if (number / 120 % 2)
        buttons.add(MoveButton.forward);
    const there = area.state.unit(enemy).body_.position - area.state.unit(who).body_.position;
    import std.math : atan2;

    area.receive(who, MoveInput(number, 0, [Input(buttons, encodeFacing(atan2(there.y, there.x)))]));
    if (random.below(20) == 0)
        area.receive(who, CastSpell(++request, spells[random.below(cast(uint) spells.length)], cast(ushort) enemy.value, 0));
    if (random.below(200) == 0)
        area.receive(who, SetAttack(cast(ushort) enemy.value));
}

unittest // whole fights: a client that only reads the messages knows the same as the server, and each press gets an answer
{
    auto tables = baseline;
    uint[][2] spells;
    foreach (ref row; tables.classSpells)
        foreach (i, class_; [mage, rogue])
            if (row.class_ == class_)
                spells[i] ~= row.spell.value;
    uint finished, hidden, worst;
    foreach (ulong seed; 1 .. 21)
    {
        auto area = duel(tables, mage, rogue, 20, false, seed);
        auto random = Random(seed);
        Client[2] clients;
        uint[2] requests;
        area.enter(first);
        area.enter(second);
        uint number;
        size_t[2] answers;
        for (; number < 60 * 60 * 3 && !area.isOver; )
        {
            number++;
            fumble(area, first, second, spells[0], random, requests[0], number);
            fumble(area, second, first, spells[1], random, requests[1], number);
            run(area, clients[0], clients[1], 16);
            foreach (i, ref client; clients)
            {
                answers[i] += client.answers.map!(a => a.request).array.length;
                client.forget();
                hidden += client.units.length == 1;
                foreach (id, ref seen; client.units)
                {
                    const unit = &area.state.unit(UnitId(id));
                    if (id == i + 1 || !unit.alive)
                        assert(seen.vitals.health == unit.health);
                    const shown = unit.auras.filter!(aura => !area.state.rules.isPassive(aura.spell)).array;
                    assert(shown.length == seen.auras.length);
                    foreach (ref aura; shown)
                        assert(seen.auras.byValue.any!(state => state.spell == aura.spell.value));
                }
            }
        }
        finished += area.isOver;
        foreach (i, ref client; clients)
        {
            assert(answers[i] >= requests[i] - 1);                      // the last one may still wait
            assert(!area.isOver || client.match.phase == MatchPhase.over && client.match.winner < 2);
            worst = max(worst, cast(uint)(client.bytes * 60 / number));
        }
    }
    assert(finished >= 18 && hidden > 0);
    assert(worst < 4000);                                               // bytes a second; audit 8 thought of 4300 for six players
}
