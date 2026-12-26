/// The spirits that change blows, stuns, defences and Dash by rules of their own, and pairs. On the real rows, worked out by hand from docs/PLANS.md, section 54.
module engine.apps.studio.test.spiritkinds;

import engine.apps.studio.test.given : eventsOf, given, has;
import engine.apps.studio.test.livingweapon : order;
import engine.core.flags : Flags;
import engine.core.math : length, Vec3;
import engine.core.time : fromMs, Ticks;
import engine.game.auras : hasAura, removeAuras;
import engine.game.cast_ : cooldownEnds, whyNot;
import engine.game.control : Button, MoveInput;
import engine.game.damage : apply, Hit;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.space : canSee;
import engine.game.spirits : settle;
import engine.game.step : step, StopCasting, UseSpell;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : canFind, filter, map, sum;
import std.array : array;
import std.conv : text;
import std.math : abs, PI;

private enum me = UnitId(1), foe = UnitId(2);
private enum melee = ClassId(3), weaponCaster = ClassId(4), machine = ClassId(5), hacker = ClassId(7), blade = ClassId(8);
private enum swarm = 502, storedPain = 508, sand = 509, candle = 510, sharedShield = 511, evilEye = 512, shadowBind = 513, secondChain = 515, redThread = 516, afterimage = 517,
    flashStep = 518, twoSteps = 519, hook = 520, overtime = 529;
private enum pin = SpellId(61), dash = SpellId(70), slashTag = 90, defenceTag = 92;     // Pin: 2.5 s
private alias Keys = Flags!Button;

private SpellId[] ids(const uint[] numbers...)
{
    return numbers.map!(number => SpellId(number)).array;
}

private SpellId button(const World w, ClassId class_, uint tag)
{
    foreach (ref row; w.rules.tables.classButtons)
        if (row.class_ == class_ && row.tag == TagId(tag))
            return row.spell;
    assert(0);
}

/// With these talents, and what they bring.
private World wearing(ClassId class_, const uint[] talents...)
{
    auto w = given(class_, null, class_ == machine ? melee : machine);
    w.unit(me).talents = talents.map!(id => TalentId(id)).array;
    settle(w.rules, w.unit(me), w.lastAuraId);
    return w;
}

private void wait(World w, uint ms)
{
    const until = w.now + fromMs(ms);
    while (w.now < until && !w.ended)
        step(w, null);
}

private bool works(World w, uint spirit)
{
    return eventsOf!SpellTriggered(w).map!(told => told.spell == SpellId(spirit)).canFind(true);
}

/// Without the swing that the button begins.
private int taken(World w, UnitId who)
{
    return eventsOf!Damaged(w).filter!(hit => hit.target == who && hit.spell).map!(hit => hit.amount + hit.absorbed).sum;
}

private UnitId another(World w, ubyte side, Vec3 at)
{
    return w.spawn(machine, 80, side, Body(at, PI));
}

private Ticks lengthOf(const World w, UnitId who, SpellId spell)
{
    foreach (ref aura; w.unit(who).auras)
        if (aura.spell == spell)
            return aura.length;
    return Ticks(0);
}

private void blow(World w, UnitId from, UnitId at, double amount)
{
    apply(w, Hit(from, at, SpellId.init, Schools(School.arcane), Defense.magic, Outcome.hit, false, true, amount));
}

private void go(World w, UnitId target, Keys keys = Keys(Button.forward), float facing = 0)
{
    step(w, [order(me, UseSpell(dash, target, 1, 0, MoveInput(0, keys, facing)))]);
}

unittest // Swarm: a third each for the enemy and the two nearest within 8 yards. Alone, the enemy takes all of it
{
    auto plain = given(melee, null, machine), alone = given(melee, ids(swarm), machine), w = given(melee, ids(swarm), machine);
    const near = another(w, 1, Vec3(0, 1, 0)), nearer = another(w, 1, Vec3(2, -3, 0)), third = another(w, 1, Vec3(0, -9, 0));
    foreach (world; [plain, alone, w])
        step(world, [order(me, UseSpell(button(world, melee, slashTag), foe))]);
    const whole = taken(plain, foe);
    assert(whole > 5000 && taken(alone, foe) == whole);
    foreach (who; [foe, near, nearer])
        assert(abs(taken(w, who) - whole / 3) <= 1, text(taken(w, who), " of ", whole));
    assert(!taken(w, third) && works(w, swarm) && !works(alone, swarm));
}

unittest // Stored Pain: Guard takes 25,000 x 0.7. Of 10,000 a third, 3,300, waits as 3 thousands for the next main attack, and only for one
{
    int[2] first;
    foreach (i, wears; [true, false])
    {
        auto w = given(blade, wears ? ids(storedPain) : null, melee);
        trigger(w, w.unit(me), button(w, blade, defenceTag), UnitId.init);
        foreach (ref aura; w.unit(me).auras)
            foreach (ref effect; aura.effects)
                if (w.rules.effect(effect.def).aura == AuraKind.absorb)
                    assert(abs(effect.amount - (wears ? 17_500 : 25_000)) < 1, text(effect.amount));
        blow(w, foe, me, 10_000);
        uint stacks;
        foreach (ref aura; w.unit(me).auras)
            if (aura.spell == SpellId(531))
                stacks = aura.stacks;
        assert(stacks == (wears ? 3 : 0), text(stacks));
        step(w, [order(me, UseSpell(button(w, blade, slashTag), foe))]);
        first[i] = taken(w, foe);
        assert(!has(w, me, SpellId(531)));
    }
    assert(first[0] - first[1] > 2000 && first[0] - first[1] <= 3500, text(first));
}

unittest // Clinging Sand: whoever strikes from 3 yards is slowed for 2 s, from 20 nobody is
{
    foreach (far; [false, true])
    {
        auto w = given(hacker, ids(sand), melee);
        if (far)
            w.unit(foe).body_.position.x += 17;
        trigger(w, w.unit(me), button(w, hacker, defenceTag), UnitId.init);
        blow(w, foe, me, 5000);
        step(w, null);
        assert(has(w, foe, SpellId(532)) == !far, text(far));
    }
}

unittest // Last Candle: a killing blow leaves 3 s with nothing but the flame. Then one falls, once a round. If an enemy falls meanwhile, one stays with a tenth
{
    import engine.game.heal : heal;
    foreach (wins; [false, true])
    {
        auto w = given(melee, ids(candle), machine);
        another(w, 1, Vec3(8, 0, 0));
        blow(w, foe, me, 10_000_000);
        assert(w.unit(me).alive && w.unit(me).health == 1);
        blow(w, foe, me, 10_000_000);
        heal(w, me, w.unit(me), SpellId.init, 50_000, Outcome.hit, false);
        assert(w.unit(me).alive && w.unit(me).health == 1);
        wait(w, 2500);
        assert(w.unit(me).alive);
        if (wins)
            blow(w, me, foe, 10_000_000);
        wait(w, 600);
        assert(w.unit(me).alive == wins);
        if (!wins)
            continue;
        assert(w.unit(me).health == cast(int)(w.unit(me).stat(Stat.maxHealth) / 10));
        blow(w, UnitId(3), me, 10_000_000);
        assert(!w.unit(me).alive);
    }
}

unittest // Shared Shield: Field takes 45,000 x 0.67, and the nearer of two friends gets half of that. With both 16 yards away it takes all of its 45,000
{
    foreach (alone; [false, true])
    {
        auto w = given(hacker, ids(sharedShield), melee);
        w.unit(foe).body_.position.x += 17;         // in reach of an enemy no Field stands
        const friend = another(w, 0, Vec3(alone ? -19 : -6, -3, 0)), further = another(w, 0, Vec3(alone ? -19 : -12, -3, 0));
        step(w, [order(me, UseSpell(button(w, hacker, defenceTag), UnitId.init))]);
        double[3] shields = 0;
        foreach (i, who; [me, friend, further])
            foreach (ref aura; w.unit(who).auras)
                foreach (ref effect; aura.effects)
                    if (w.rules.effect(effect.def).aura == AuraKind.absorb)
                        shields[i] += effect.amount;
        assert(abs(shields[0] - (alone ? 45_000 : 30_150)) < 1 && abs(shields[1] - (alone ? 0 : 15_075)) < 1 && !shields[2] && works(w, sharedShield) == !alone, text(shields));
    }
}

unittest // Evil Eye: 8 s after a stun. Red Thread: 4 s, for whoever gets out before the time, and then no camouflage hides them
{
    auto w = given(weaponCaster, ids(evilEye, redThread), machine);
    trigger(w, w.unit(me), pin, foe);
    assert(lengthOf(w, foe, SpellId(535)) == fromMs(8000) && !has(w, foe, SpellId(537)));
    removeAuras(w, w.unit(foe), AuraEnd.removed, (const ref aura) => aura.spell == pin);
    assert(lengthOf(w, foe, SpellId(537)) == fromMs(4000));
    trigger(w, w.unit(foe), SpellId(285), UnitId.init);
    assert(canSee(w, w.unit(me), w.unit(foe)));
    wait(w, 4100);
    assert(!has(w, foe, SpellId(537)));
    auto waits = given(weaponCaster, ids(redThread), machine);
    trigger(waits, waits.unit(me), pin, foe);
    wait(waits, 2800);
    assert(!has(waits, foe, pin) && !has(waits, foe, SpellId(537)), "it only ran out");
}

unittest // Shadow Bind: Pin's 2.5 s become a root of 3.75, which a blow does not end. Second Chain: 1.875 s, and 1.25 for the nearest within 8 yards. Both: 2.8125 and 1.875
{
    foreach (kind; 0 .. 3)
    {
        auto w = given(weaponCaster, kind == 0 ? ids(shadowBind) : kind == 1 ? ids(secondChain) : ids(shadowBind, secondChain), machine);
        const next = another(w, 1, Vec3(0, 2, 0)), beyond = another(w, 1, Vec3(0, -10, 0));
        trigger(w, w.unit(me), pin, foe);
        const holds = kind == 1 ? pin : SpellId(536);
        const longer = 1 - w.unit(foe).stat(Stat.holdResist) / 100;            // a body can be held longer or shorter
        bool nearly(Ticks a, double ms) => abs(a.count - ms * longer * 60 / 1000) <= 2;
        assert(nearly(lengthOf(w, foe, holds), [3750, 1875, 2812.5][kind]) && has(w, foe, pin) == (kind == 1), text(kind, " ", lengthOf(w, foe, holds)));
        assert(nearly(lengthOf(w, next, holds), [0, 1250, 1875][kind]) && !lengthOf(w, beyond, holds).count, text(kind, " ", lengthOf(w, next, holds)));
        assert(hasAura(w, w.unit(foe), kind == 1 ? AuraKind.stun : AuraKind.root) && works(w, shadowBind) == (kind != 1));
        blow(w, me, foe, 5000);
        assert(has(w, foe, holds));
    }
}

unittest // Afterimage: Dash takes 20 s to come back, and for 1.5 s an image takes what is aimed at one
{
    auto w = given(weaponCaster, ids(afterimage), weaponCaster);
    go(w, UnitId.init, Keys(Button.back));
    assert(cooldownEnds(w, w.unit(me), w.rules.spell(dash)) == w.now + fromMs(20_000) && lengthOf(w, me, SpellId(538)) == fromMs(1500));
    foreach (taken; [true, false])
    {
        wait(w, 300);
        w.unit(foe).cooldowns = null;
        w.unit(foe).globalCooldownEnds = w.now;
        step(w, [order(foe, UseSpell(pin, me, 1))]);
        assert(has(w, me, pin) != taken && !has(w, me, SpellId(538)), text(taken));
    }
}

unittest // Flash Step: 2 yards behind whoever is within 10, and looks. Otherwise 8 - 4 yards. With Read it reaches 18, if they show what they have
{
    foreach (far; [false, true])
        foreach (reads; [false, true])
        {
            auto w = reads ? wearing(weaponCaster, 112, 118) : given(weaponCaster, ids(flashStep), machine);
            if (far)
                w.unit(foe).body_.position.x += 12;     // 15 yards
            if (reads)
                trigger(w, w.unit(me), SpellId(535), foe);
            go(w, foe);
            wait(w, 600);
            const wanted = far && !reads ? 1 : w.unit(foe).body_.position.x + 2;
            assert(abs(w.unit(me).body_.position.x - wanted) < 0.1, text(far, reads, " ", w.unit(me).body_.position));
        }
}

unittest // Two Steps: 4 yards each, twice at once. Then the first is back 15 s after it was used, and the second 15 s later
{
    auto w = given(weaponCaster, ids(twoSteps), machine);
    w.unit(foe).body_.position.y += 9;
    const start = w.unit(me).body_.position.x;
    go(w, UnitId.init);
    const first = w.now;
    wait(w, 1000);
    assert(abs(w.unit(me).body_.position.x - start - 4) < 0.01, text(w.unit(me).body_.position.x - start));
    assert(cooldownEnds(w, w.unit(me), w.rules.spell(dash)) <= w.now);
    go(w, UnitId.init);
    wait(w, 1000);
    assert(abs(w.unit(me).body_.position.x - start - 8) < 0.01);
    assert(abs((cooldownEnds(w, w.unit(me), w.rules.spell(dash)) - first).count - fromMs(15_000).count) <= 1);
    wait(w, 13_100);
    go(w, UnitId.init);
    assert(cooldownEnds(w, w.unit(me), w.rules.spell(dash)) > w.now + fromMs(14_000));      // the second is still away
}

unittest // Hook: the wall in the west is 18.7 yards away, and one lands at it. In the open one dashes as always
{
    foreach (toWall; [true, false])
    {
        auto w = given(weaponCaster, ids(hook), machine);
        w.unit(foe).body_.position.y += 9;
        const start = w.unit(me).body_.position;
        go(w, UnitId.init, toWall ? Keys(Button.back) : Keys(Button.forward));
        wait(w, 1000);
        assert(toWall ? abs(w.unit(me).body_.position.x + 21.67) < 0.6 : abs(length(w.unit(me).body_.position - start) - 8) < 0.01, text(w.unit(me).body_.position));
    }
}

unittest // Pairs. False Self: a feint leaves the image. Heartbeat: the second half shows them for 2 s. Sandstorm: out of a stun, and whoever stands within 5 yards flies 6
{
    auto w = wearing(machine, 114, 117);
    w.unit(foe).body_.position.x += 6;
    step(w, [order(me, UseSpell(button(w, machine, 93), foe, 5))]);
    wait(w, 300);
    step(w, [order(me, StopCasting(5))]);
    assert(has(w, me, SpellId(540)) && !has(w, me, SpellId(538)) && works(w, 540));

    auto heart = wearing(melee, 101, 116);
    step(heart, [order(me, UseSpell(button(heart, melee, slashTag), foe))]);
    assert(!has(heart, foe, SpellId(542)));
    wait(heart, 600);
    assert(lengthOf(heart, foe, SpellId(542)) == fromMs(2000));

    auto storm = wearing(machine, 107, 109);
    trigger(storm, storm.unit(foe), pin, me);
    const from = storm.unit(foe).body_.position;
    step(storm, [order(me, UseSpell(button(storm, machine, defenceTag), UnitId.init))]);
    wait(storm, 1000);
    assert(abs(length(storm.unit(foe).body_.position - from) - 6) < 0.1, text(storm.unit(foe).body_.position));
}

unittest // What is ready to take fits: three for each spec, each spec's own names, nothing left over but one point
{
    import engine.apps.studio.tables : LookTables;
    import engine.assets.content : Content;
    import engine.game.spirits : costOf, pointsOf, SetFailure, whyNotWear;
    const rules = given(melee, null, machine).rules;
    const builds = Content.named("../..", "free").load!LookTables.builds;
    assert(builds.length == 30);
    foreach (i, ref row; builds)
    {
        assert(whyNotWear(rules, row.class_, row.talents.dup) == SetFailure.none, text(row.class_.value, row.title));
        assert(pointsOf(rules, row.talents) - costOf(rules, row.talents) <= 1);
        assert(row.class_ == builds[i / 3 * 3].class_ && (i % 3 == 0 || row.title != builds[i - 1].title));
    }
}

unittest // The Overtime Vow lets all of them sleep for the first 20 s of a fight, and a borrowed button too
{
    auto w = given(melee, null, machine);
    w.unit(me).talents = [TalentId(101), TalentId(116), TalentId(123)];
    settle(w.rules, w.unit(me), w.lastAuraId);
    assert(has(w, me, SpellId(501)) && has(w, me, SpellId(516)));
    w.unit(me).talents ~= TalentId(129);
    step(w, null);
    const borrowed = w.rules.talent(TalentId(123)).spell;
    assert(!has(w, me, SpellId(501)) && !has(w, me, SpellId(516)));
    import engine.game.forms : hasButton;
    assert(!hasButton(w, w.unit(me), borrowed));
    blow(w, foe, me, 100);
    foreach (i; 0 .. 21)
    {
        blow(w, foe, me, 100);
        wait(w, 1000);
        w.unit(me).health = cast(int) w.unit(me).stat(Stat.maxHealth);
    }
    assert(has(w, me, SpellId(501)) && has(w, me, SpellId(516)) && hasButton(w, w.unit(me), borrowed));
}
