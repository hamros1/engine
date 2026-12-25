/// The machine body's caster on the real rows: a held wire, a spent virus, smoke, burning oil, a flash and a jammed ability. Worked out by hand.
module engine.apps.studio.test.hacker;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.core.math : Vec3;
import engine.game.cast_ : cooldownEnds, whyNot;
import engine.game.channel : heldBy;
import engine.game.defs;
import engine.game.events;
import engine.game.powers : gain;
import engine.game.space : isClear;
import engine.game.step : Command, Move, step, StopAttack;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any, count, filter;
import std.array : array;
import std.conv : text;
import std.math : abs, PI;

private enum hacker = ClassId(7), melee = ClassId(3), caster = ClassId(4), machine = ClassId(5);
private enum one = UnitId(1), two = UnitId(2);
private enum wire = SpellId(116), virus = SpellId(117), overload = SpellId(118), burst = SpellId(119), glitch = SpellId(120), smoke = SpellId(121),
    oil = SpellId(122), slowed = SpellId(123), fire = SpellId(124), flash = SpellId(125), field = SpellId(126), crash = SpellId(127);

private bool has(World w, UnitId who, SpellId spell) => w.unit(who).auras.any!(a => a.spell == spell);

/// Ten yards apart in the open, looking at each other.
private World pair(ClassId other = melee, ulong seed = 1)
{
    auto w = duel(hacker, seed, other);
    w.unit(one).body_.position = Vec3(-5, -3, 0);
    w.unit(two).body_.position = Vec3(5, -3, 0);
    return w;
}

private CastFailure why(World w, SpellId spell, UnitId who = one, UnitId whom = two) => whyNot(w, w.unit(who), spell, whom, false);

unittest // The wire: six ticks of 7,500 in three seconds. Never critical.
{
    auto w = pair;
    const hits = play(w, 185, use(one, wire.value));
    assert(hits.length == 6, text(hits.length));
    foreach (ref hit; hits)
        assert(hit.periodic && hit.amount == 7500, text(hit.amount));
    assert(!heldBy(w, one).spell && !has(w, two, wire));
}

unittest // It ends with a look away, another ability, a wall, too many yards, a stun, and Lash, which is fed by it.
{
    void ends(string how, scope void delegate(World) does, Command[] commands = null)
    {
        auto w = pair;
        play(w, 40, use(one, wire.value));
        assert(heldBy(w, one).target == two);
        does(w);
        play(w, 2, commands);
        assert(!has(w, two, wire), how);
        assert(has(w, two, SpellId(200)) == (how == "interrupt"), how);
    }
    void nothing(World w) {}

    const walk = Move(Vec3(1, 0, 0), 0), away = Move(Vec3.init, PI);
    ends("away", &nothing, [order(one, away)]);
    ends("range", (w) { w.unit(two).body_.position.x = -5 + 25 + 3 + 5 + 0.5f; });
    ends("wall", (w) { w.unit(one).body_.position = Vec3(6, 3, 0); w.unit(two).body_.position = Vec3(6, 9, 0); });
    ends("stun", (w) { import engine.game.launch : trigger; trigger(w, w.unit(two), SpellId(73), one); });
    ends("interrupt", (w) { import engine.game.launch : trigger; w.unit(two).body_.position.x = -2; trigger(w, w.unit(two), SpellId(57), one);
        assert(has(w, one, SpellId(57))); });

    auto w = pair;
    play(w, 95, use(one, wire.value));       // the global cooldown is 90 steps
    play(w, 1, use(one, virus.value));
    assert(!heldBy(w, one).spell && has(w, two, virus));
    // What is off the global cooldown does not let go.
    w = pair;
    play(w, 40, use(one, wire.value));
    play(w, 2, use(one, field.value));
    assert(heldBy(w, one).spell == wire && has(w, one, field));
    // And it can begin on the run.
    w = pair;
    play(w, 3, order(one, walk));
    assert(why(w, wire) == CastFailure.none);
}

unittest // Overload: without the Virus one hit, with it a second, and the Virus is gone. Only one's own.
{
    foreach (infected; [false, true])
    {
        auto w = pair(melee, 3);        // nothing misses
        if (infected)
        {
            play(w, 1, use(one, virus.value));
            play(w, 95);
            assert(has(w, two, virus));
        }
        const hits = play(w, 62, use(one, overload.value)).filter!(h => !h.periodic).array;
        assert(hits.length == 1 + infected && hits[0].spell == overload);
        if (infected)
            assert(hits[1].spell == burst || hits[0].spell == burst);
        assert(!has(w, two, virus));
    }
}

unittest // Glitch: what the enemy used last waits five seconds, all else goes on.
{
    auto w = pair;
    w.unit(two).body_.position.x = -2;
    play(w, 1, use(two, 53), order(two, StopAttack()));
    play(w, 100);
    assert(why(w, SpellId(53), two, one) == CastFailure.none);
    play(w, 1, use(one, glitch.value));
    assert(cooldownEnds(w, w.unit(two), w.rules.spell(SpellId(53))) == w.now + (w.now - w.now) + typeof(w.now - w.now)(300));
    assert(why(w, SpellId(53), two, one) == CastFailure.cooldown && why(w, SpellId(54), two, one) == CastFailure.none);
    play(w, 300);
    assert(why(w, SpellId(53), two, one) == CastFailure.none);
}

unittest // Smoke of six yards for six seconds: nobody reaches in or out, and inside everything works.
{
    import engine.apps.studio.test.talents : with_;
    auto w = with_(hacker, smoke, caster);
    w.unit(one).body_.position = Vec3(-5, -3, 0);
    w.unit(two).body_.position = Vec3(5, -3, 0);
    play(w, 1, use(one, smoke.value));
    assert(!isClear(w, w.unit(one), w.unit(two)) && why(w, SpellId(65), two, one) == CastFailure.notInSight && why(w, virus) == CastFailure.notInSight);
    w.unit(two).body_.position.x = 0.9f;        // 5.9 yards from the middle
    assert(why(w, SpellId(65), two, one) == CastFailure.none);
    w.unit(two).body_.position.x = 1.1f;
    assert(why(w, SpellId(65), two, one) == CastFailure.notInSight);
    play(w, 358);
    assert(w.zones.length == 1);
    play(w, 2);
    assert(!w.zones.length && why(w, SpellId(65), two, one) == CastFailure.none);
}

unittest // Oil slows who stands in it, and burns once when Overload hits somebody inside.
{
    auto w = pair(melee, 3);        // nothing misses
    w.unit(two).body_.position.x = 9;
    play(w, 2, use(one, oil.value));
    assert(w.zones.length == 1 && w.zones[0].at == w.unit(two).body_.position && has(w, two, slowed) && !has(w, one, slowed));
    // Outside it lets go within its second and a half, and Overload does not light it.
    w.unit(two).body_.position.x = 2;
    play(w, 95);
    assert(!has(w, two, slowed));
    auto hits = play(w, 62, use(one, overload.value));
    assert(w.zones.length == 1 && !hits.any!(h => h.spell == fire));
    w.unit(two).body_.position.x = 9;
    w.unit(one).cooldowns = null;
    play(w, 95);
    w.unit(one).cooldowns = null;
    hits = play(w, 62, use(one, overload.value));
    assert(!w.zones.length && hits.count!(h => h.spell == fire) == 1);
}

unittest // The flash blinds who looks. Blind, one reaches eight yards and not nine.
{
    foreach (looks; [true, false])
    {
        auto w = pair(caster);
        w.unit(two).body_.facing = looks ? PI : 0;
        play(w, 1, use(one, flash.value));
        assert(has(w, two, flash) == looks);
        if (!looks)
            continue;
        w.unit(two).body_.position.x = 4;       // nine yards
        assert(why(w, SpellId(65), two, one) == CastFailure.outOfRange);
        w.unit(two).body_.position.x = 2.9f;
        assert(why(w, SpellId(65), two, one) == CastFailure.none);
    }
}

unittest // The field takes 4,500 and is gone as soon as an enemy could strike.
{
    auto w = pair;
    play(w, 1, use(one, field.value));
    play(w, 60);
    assert(has(w, one, field));
    w.unit(two).body_.position.x = -1;
    play(w, 1);
    assert(!has(w, one, field));
}

unittest // System Crash needs 50 Heat, takes it all, and holds whoever is within 12 yards for three seconds.
{
    auto w = pair(caster);
    gain(w, w.unit(one), Power.heat, 40);
    assert(why(w, crash, one, UnitId.init) == CastFailure.notEnoughPower);
    gain(w, w.unit(one), Power.heat, 35);
    play(w, 1, use(one, crash.value));
    assert(w.unit(one).isCasting);
    play(w, 121);
    assert(w.unit(one).powers[Power.heat].whole == 0 && has(w, two, crash), text(w.unit(one).powers[Power.heat].whole));
    assert(why(w, SpellId(65), two, one) == CastFailure.lockedOut);
    play(w, 181);
    assert(why(w, SpellId(65), two, one) == CastFailure.none);
}

unittest // 50 Heat is enough although it cools during the cast, and it never goes below nothing. Overload lights the oil.
{
    auto w = pair(caster);
    gain(w, w.unit(one), Power.heat, 50);
    play(w, 1, use(one, crash.value));
    play(w, 121);
    assert(has(w, two, crash) && w.unit(one).powers[Power.heat].whole == 0 && w.unit(one).powers[Power.heat].parts >= 0);

    foreach (seed; 1 .. 12)
    {
        w = pair(melee, seed);
        play(w, 1, use(one, oil.value));
        w.unit(one).globalCooldownEnds = w.now;
        const hits = play(w, 62, use(one, overload.value));
        assert(hits.any!(h => h.spell == overload && h.amount > 0) && !w.zones.length && hits.any!(h => h.spell == fire), text(seed));
    }
}

unittest // Blind, one reaches nobody beyond eight yards with what goes all around, either. The field holds behind a wall.
{
    auto w = pair(hacker);
    gain(w, w.unit(two), Power.heat, 90);
    play(w, 1, use(two, crash.value));
    play(w, 60);
    play(w, 1, use(one, flash.value));
    assert(has(w, two, flash));
    play(w, 65);
    assert(!has(w, one, crash) && !w.unit(two).isCasting);

    w = pair;
    play(w, 1, use(one, field.value));
    w.unit(one).body_.position = Vec3(6, 4.2f, 0);      // a pillar of three yards between them
    w.unit(two).body_.position = Vec3(6, 7.8f, 0);
    play(w, 1);
    assert(has(w, one, field));
}

unittest // The computer uses all of it, and every fight ends.
{
    import engine.apps.studio.tables : LookTables;
    import engine.apps.studio.test.practice : drill;
    import engine.assets.content : Content;

    bool[SpellId] used;
    foreach (other; [melee, caster, machine])
    foreach (seed; 0 .. 6)
    {
        auto w = duel(hacker, seed + 1, other);
        w.unit(one).body_.position.x = -10;
        w.unit(two).body_.position.x = 10;
        auto left = drill(w, seed * 2 + 1, one), right = drill(w, seed * 2 + 2);
        int steps;
        while (w.unit(one).alive && w.unit(two).alive)
        {
            step(w, left.think(w, one, two).dup ~ right.think(w, two, one).dup);
            foreach (ref event; w.events)
            {
                import std.sumtype : match;
                event.match!((const CastLaunched go) { if (go.caster == one) used[go.spell] = true; }, (const _) {});
            }
            assert(++steps < 60 * 120, text(other, " ", seed));
        }
    }
    foreach (ref move; Content.named("../..", "free").load!LookTables.practiceMoves)
        if (move.spell != crash && move.spell != SpellId(285))    // needs 50 Heat and two seconds beside an enemy. The other is a talent after 40 s
            assert(move.practice != 5 || move.spell in used, text(move.spell));
}

unittest // At a hundred the caster overheats: empty and helpless for 180 steps. No alarm, and Reboot is no way out.
{
    enum overheated = SpellId(104), alarm = SpellId(223), reboot = SpellId(102);
    auto w = pair;
    gain(w, w.unit(one), Power.heat, 100);
    play(w, 1);
    const me = w.unit(one);
    assert(me.powers[Power.heat].whole == 0 && has(w, one, overheated) && !has(w, one, alarm));
    foreach (id; [wire, reboot])
        assert(why(w, id) == CastFailure.lockedOut);
    play(w, 178);
    assert(has(w, one, overheated));
    play(w, 3);
    assert(!has(w, one, overheated) && why(w, reboot) == CastFailure.none);
}
