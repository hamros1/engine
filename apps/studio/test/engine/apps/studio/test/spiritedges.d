/// Where a spirit meets something else: a stun that strikes several, walls, sleepers, the air, a button that strikes late, two flames at once. From the real
/// buttons on the real rows, worked out by hand from docs/PLANS.md, section 54.
module engine.apps.studio.test.spiritedges;

import engine.apps.studio.test.given : eventsOf, given, has;
import engine.apps.studio.test.livingweapon : order;
import engine.apps.studio.test.rows : even;
import engine.apps.studio.test.spirits : button, wait;
import engine.assets.content : Content;
import engine.core.flags : Flags;
import engine.core.math : length, Vec3;
import engine.core.time : fromMs, Ticks;
import engine.game.auras : hasAura;
import engine.game.cast_ : whyNot;
import engine.game.control : Button, MoveInput;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.mapdata : buildCollision, MapSolidDef, MapTables, SolidKind;
import engine.game.rules : Rules;
import engine.game.spirits : settle;
import engine.game.step : Move, step, UseSpell;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : filter, map, sum;
import std.array : array;
import std.conv : text;
import std.math : abs, PI;

private enum me = UnitId(1), foe = UnitId(2);
private enum melee = ClassId(3), weaponCaster = ClassId(4), machine = ClassId(5), weaponHealer = ClassId(6), hacker = ClassId(7);
private enum mainAttack = 90, defence = 92, setup = 93;
private enum pin = SpellId(61), dash = SpellId(70), sleep = SpellId(470), flame = SpellId(533);
private enum uint swarm = 102, storedPain = 108, candle = 110, evilEye = 112, shadowBind = 113, secondChain = 115, afterimage = 117, flashStep = 118, twoSteps = 119, hook = 120;     // talents
private alias Keys = Flags!Button;

/// With these spirits, as after a choice, and with these walls besides those of the court.
private World wearing(ClassId class_, const uint[] talents, ClassId other = machine, MapSolidDef[] walls = null)
{
    const content = Content.named("../..", "free");
    const rules = new Rules(even(content.load!Tables));
    auto map = content.at.load!MapTables;
    map.solids ~= walls;
    auto w = new World(rules, buildCollision(map), rules.tables.matchModes[0].id, 1);
    w.spawn(class_, 80, 0, Body(Vec3(-3, -3, 0), 0));
    w.spawn(other, 80, 1, Body(Vec3(0, -3, 0), PI));
    wear(w, me, talents);
    return w;
}

private void wear(World w, UnitId who, const uint[] talents...)
{
    w.unit(who).talents = talents.map!(id => TalentId(id)).array;
    settle(w.rules, w.unit(who), w.lastAuraId);
}

private void blow(World w, UnitId from, UnitId at, double amount)
{
    apply(w, Hit(from, at, SpellId.init, Schools(School.arcane), Defense.magic, Outcome.hit, false, true, amount));
}

/// How long somebody is held by what the wearer has just put on them.
private Ticks held(const World w, UnitId who)
{
    foreach (ref aura; w.unit(who).auras)
        foreach (ref effect; aura.effects)
            if (aura.caster == me && (w.rules.effect(effect.def).aura == AuraKind.stun || w.rules.effect(effect.def).aura == AuraKind.root))
                return aura.length;
    return Ticks(0);
}

unittest // Bone Forest stuns one of two, and Second Chain treats that as every stun of one: three quarters for the first, and half for the nearest beside them. The same as a root
{
    foreach (binds; [false, true])
    {
        Ticks[3][2] times;
        foreach (i, chains; [false, true])
        {
            auto w = wearing(melee, (binds ? [shadowBind] : null) ~ (chains ? [secondChain] : null));
            w.unit(foe).body_.position.x = 2;
            const second = w.spawn(machine, 80, 1, Body(Vec3(0, 1, 0), PI)), outside = w.spawn(machine, 80, 1, Body(Vec3(9.9, -3, 0), PI));
            step(w, [order(me, UseSpell(button(w, melee, setup), foe, 1))]);
            for (int k = 0; k < 60 && !held(w, foe).count; k++)
                step(w, null);
            times[i] = [held(w, foe), held(w, second), held(w, outside)];
            foreach (who; [foe, second, outside])
                foreach (ref entry; w.unit(who).diminishing)
                    assert(entry.uses == 1, text(who.value, " ", entry));
        }
        assert(times[0][0].count > 60 && !times[0][1].count && !times[0][2].count && !times[1][2].count, text(times));
        assert(abs(times[1][0].count * 4 - times[0][0].count * 3) <= 6 && abs(times[1][1].count * 2 - times[0][0].count) <= 2, text(times));
    }
}

unittest // Dash with each of the four: in the air as on the ground, once until one lands, and a jump out of it goes on at 12 yards a second
{
    foreach (wears; [afterimage, flashStep, twoSteps, hook])
        foreach (jumpsFirst; [true, false])
        {
            auto w = wearing(weaponCaster, [wears]);
            w.unit(foe).body_.position.x = 3;
            const at = wears == flashStep ? foe : UnitId.init;
            const keys = MoveInput(0, Keys(wears == hook ? Button.back : Button.forward), 0);
            const body_ = &w.unit(me).body_;
            if (jumpsFirst)
            {
                step(w, [order(me, Move(Vec3.init, 0, true))]);
                foreach (_; 0 .. 8)
                    step(w, null);
                assert(body_.medium == Medium.air);
            }
            step(w, [order(me, UseSpell(dash, at, 1, 0, keys))]);
            assert(body_.travel.remaining && body_.airTravelled == jumpsFirst, text(wears, " ", jumpsFirst));
            if (jumpsFirst)
            {
                while (body_.travel.remaining)
                    step(w, null);
                w.unit(me).cooldowns = null;
                assert(body_.medium == Medium.air && whyNot(w, w.unit(me), dash, UnitId.init, false, false, keys) != CastFailure.none, text(wears));
                continue;
            }
            foreach (_; 0 .. 2)
                step(w, null);
            step(w, [order(me, Move(Vec3.init, 0, true))]);
            assert(body_.medium == Medium.air && abs(length(Vec3(body_.velocity.x, body_.velocity.y, 0)) - 12) < 0.01, text(wears, " ", body_.velocity));
        }
}

unittest // Stored Pain: Field has taken 45,000 x 0.7 = 31,500, and a third of that waits as 10 thousands. The first tick of Wire takes them, and so does the first blow of Barrage
{
    foreach (class_; [hacker, machine])
    {
        int[2] whole, first;
        foreach (i, pained; [false, true])
        {
            auto w = wearing(class_, [storedPain], weaponCaster);
            foreach (ref power; w.unit(me).powers)
                power.parts = 60 * powerUnit;       // from 50 Heat on Strike is Barrage
            if (class_ == hacker)
            {
                w.unit(foe).body_.position.x = 14;          // in reach of an enemy no Field stands
                step(w, [order(me, UseSpell(button(w, class_, defence), UnitId.init, 1))]);
            }
            if (pained && class_ == hacker)
                blow(w, foe, me, 60_000);
            else if (pained)
                foreach (_; 0 .. 10)
                    trigger(w, w.unit(me), SpellId(531), me);
            w.unit(foe).body_.position.x = 0;
            assert(!pained || has(w, me, SpellId(531)));
            step(w, [order(me, UseSpell(button(w, class_, mainAttack), foe, 2))]);
            assert(!has(w, me, SpellId(531)));
            foreach (_; 0 .. 200)
            {
                foreach (hit; eventsOf!Damaged(w))
                    if (hit.source == me && hit.spell)
                    {
                        if (!first[i])
                            first[i] = hit.amount + hit.absorbed;
                        whole[i] += hit.amount + hit.absorbed;
                    }
                step(w, null);
            }
        }
        // what a machine or a weapon takes off everything it takes off this too
        assert(first[1] - first[0] > 8000 && first[1] - first[0] <= 10_500 && abs(whole[1] - whole[0] - (first[1] - first[0])) <= 10, text(class_.value, " ", first, " ", whole));
    }
}

unittest // Behind a wall from the enemy, or asleep, somebody who stands close is left alone by Swarm and by Second Chain, and the enemy bears all of it
{
    foreach (kind; ["open", "wall", "asleep"])
        foreach (wears; [swarm, secondChain])
        {
            auto w = wearing(weaponCaster, [wears], machine, kind == "wall" ? [MapSolidDef(900, SolidKind.box, Vec3(0, -6, 0), Vec3(10, 1, 6))] : null);
            const beside = w.spawn(machine, 80, 1, Body(Vec3(0, kind == "wall" ? -9 : 1, 0), PI));
            if (kind == "asleep")
                trigger(w, w.unit(me), sleep, beside);
            const most = w.unit(beside).health;
            step(w, [order(me, UseSpell(button(w, weaponCaster, wears == swarm ? mainAttack : setup), foe, 1))]);
            wait(w, 1000);
            assert((w.unit(beside).health < most || held(w, beside).count) == (kind == "open"), text(kind, " ", wears));
            assert(kind != "asleep" || has(w, beside, sleep));
        }
}

unittest // Two flames that go out in the same step: both fall, whoever's turn comes first, and the round belongs to nobody
{
    foreach (start; [1, 2])
    {
        auto w = wearing(melee, [candle], melee);
        wear(w, foe, candle);
        while (w.now <= w.rounds.begins || w.now.number % 2 != start % 2)
            step(w, null);
        blow(w, me, foe, 10_000_000);
        blow(w, foe, me, 10_000_000);
        assert(has(w, me, flame) && has(w, foe, flame));
        while (has(w, me, flame))
            step(w, null);
        assert(!w.unit(me).alive && !w.unit(foe).alive && !w.rounds.won.sum, text(start, " ", w.rounds.won));
    }
}

unittest // Last Candle once a round, also for whoever a friend raises, and where the fallen come back
{
    auto w = wearing(melee, [candle]);
    const friend = w.spawn(weaponHealer, 80, 0, Body(Vec3(-4, 0, 0), 0));
    blow(w, foe, me, 10_000_000);
    wait(w, 3200);
    assert(!w.unit(me).alive);
    trigger(w, w.unit(friend), SpellId(439), me);
    assert(w.unit(me).alive);
    blow(w, foe, me, 10_000_000);
    assert(!w.unit(me).alive && !has(w, me, flame));

    const content = Content.named("../..", "free");
    const rules = new Rules(even(content.load!Tables));
    auto held = new World(rules, buildCollision(content.at("old_crossing").load!MapTables), ModeId(4), 1);
    foreach (i; 0 .. 12)
        held.spawn(melee, 80, cast(ubyte)(i / 6), Body(Vec3(i / 6 ? 8 : -8, i % 6 * 2, 0), 0));
    wear(held, me, candle);
    int lit;
    while (held.now <= held.rounds.begins)
        step(held, null);
    foreach (life; 0 .. 2)
    {
        blow(held, UnitId(8), me, 10_000_000);
        assert(has(held, me, flame) == (life == 0));
        while (held.unit(me).alive)
            step(held, null);
        const round = held.rounds.number;
        for (int i = 0; i < 60 * 60 && !held.unit(me).alive; i++)
            step(held, null);
        assert(held.unit(me).alive && held.rounds.number == round);
    }
}

unittest // Read: the Evil Eye shows all cooldowns of an enemy, and Flash Step reaches them over 15 yards. Whoever only tells of their ultimate, with the Spoken Vow, is 4 yards of Dash away
{
    foreach (seen; [false, true])
    {
        auto w = wearing(weaponCaster, [evilEye, flashStep]);
        w.unit(foe).body_.position.x = 12;
        trigger(w, w.unit(foe), w.rules.talent(TalentId(126)).spell, foe);
        if (seen)
            trigger(w, w.unit(me), SpellId(535), foe);
        step(w, [order(me, UseSpell(dash, foe, 1, 0, MoveInput(0, Keys(Button.forward), 0)))]);
        wait(w, 600);
        assert(abs(w.unit(me).body_.position.x - (seen ? 14 : 1)) < 0.1, text(seen, " ", w.unit(me).body_.position));
    }
}

unittest // Over the network: whoever has stepped behind an enemy looks where that one looks. The enemy runs away, so that the player's own guess is wrong sometimes: then nobody is turned round
{
    import engine.apps.studio.test.online : Pair;
    import engine.apps.studio.test.repeated : Bodies;
    import engine.core.input : Key;
    import std.algorithm : max;
    auto bodies = Bodies.load();
    int steps, wrong;
    foreach (apart; [9.0f, 11.5f, 12.0f, 12.25f, 12.5f, 12.75f, 13.0f])
    {
        auto pair = new Pair(true, weaponCaster, melee, apart, "free", bodies.sides);
        auto server = cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);
        const who = UnitId(pair.connections[0].client.world.area.you);
        float speed(const Body of) => length(of.travel.velocity);
        wear(server, who, flashStep);
        pair.run(60);
        pair.key(0, Key.tab);
        pair.key(0, Key.tab, false);
        pair.key(1, Key.s);
        pair.run(20);
        const before = pair.windows[0].play.actions.controls.facing;
        pair.key(0, Key.q);                 // another way than behind them
        pair.key(0, Key.f);
        pair.key(0, Key.f, false);
        pair.run(1);
        pair.key(0, Key.q, false);
        const guessed = speed(pair.connections[0].client.world.own.state.body_) > 40;
        float fastest = 0;
        foreach (_; 0 .. 90)
        {
            pair.run(1);
            fastest = max(fastest, speed(server.unit(who).body_));
        }
        const stepped = fastest > 40, now = pair.windows[0].play.actions.controls.facing;
        assert(stepped ? abs(abs(now - before) - PI) < 0.1 : now == before, text(apart, " ", stepped, " ", before, " ", now));
        steps += stepped;
        wrong += guessed && !stepped;
    }
    assert(steps && wrong, text(steps, " ", wrong));
}

unittest // A computer with Two Steps dashes away from whoever stands before it, and keeps its second Dash until the first is back 15 s later. A player may use both at once
{
    import engine.apps.studio.test.practice : drill;
    auto w = wearing(weaponCaster, [twoSteps]);
    auto computer = drill(w, 3, me);
    Ticks[] at;
    foreach (_; 0 .. 40 * 60)
    {
        w.unit(foe).body_.position = w.unit(me).body_.position + Vec3(3, 0, 0);
        w.unit(foe).health = cast(int) w.unit(foe).stat(Stat.maxHealth);
        step(w, computer.think(w, me, foe));
        foreach (ref event; eventsOf!CastLaunched(w))
            if (event.caster == me && event.spell == dash)
                at ~= w.now - typeof(w.now).init;
    }
    assert(at.length >= 2, text(at));
    foreach (i; 1 .. at.length)
        assert(at[i] - at[i - 1] >= fromMs(14_900), text(at));
}

unittest // Over the network: the Overtime Vow. Its spirits sleep for 20 s of the fight and then wake, also on the screen of whoever wears them, and the blows go on
{
    import engine.apps.studio.test.online : Pair;
    import engine.core.input : Key;
    enum overtime = 129;
    foreach (delayed; [false, true])
    {
        auto pair = new Pair(delayed, weaponCaster, melee, 12, "free");
        auto server = cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);
        const who = UnitId(pair.connections[0].client.world.area.you);
        bool sleeps() => pair.windows[0].play.world.unit(pair.windows[0].play.own).asleep;
        wear(server, who, flashStep, overtime);
        pair.run(60);
        assert(server.unit(who).asleep && sleeps);
        pair.key(0, Key.tab);
        pair.key(0, Key.tab, false);
        foreach (_; 0 .. 25)
        {
            pair.key(0, Key.digit1);
            pair.key(0, Key.digit1, false);
            pair.run(60);
        }
        assert(!server.unit(who).asleep && !sleeps);
    }
}
