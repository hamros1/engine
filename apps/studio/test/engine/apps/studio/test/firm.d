/// Whoever an enemy has thrown, pulled or changed places with is left where they stand for eight seconds. And Bone Forest stuns one, and slows the rest.
/// The numbers are worked out by hand, on the real rows and from the real button. docs/PLANS.md, section 72.
module engine.apps.studio.test.firm;

import engine.apps.studio.test.given : eventsOf, given, has;
import engine.apps.studio.test.livingweapon : order, play, use;
import engine.core.flags : Flags;
import engine.core.math : length, Vec3;
import engine.core.time : Ticks;
import engine.game.auras : hasAura, removeAuras;
import engine.game.cast_ : whyNot;
import engine.game.control : Button, MoveInput;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.step : UseSpell;
import engine.game.unit;
import engine.game.world : World;
import std.algorithm : any, canFind, filter, map;
import std.array : array;
import std.conv : text;
import std.math : abs, PI;

private enum melee = ClassId(3), weaponCaster = ClassId(4), hunter = ClassId(8), psychic = ClassId(10), support = ClassId(12);
private enum one = UnitId(1), two = UnitId(2);
private enum impale = SpellId(55), pin = SpellId(61), wallHit = SpellId(73), dash = SpellId(70), chain = SpellId(132), collapse = SpellId(155), pull = SpellId(165),
    swap = SpellId(255), forest = SpellId(236), bone = SpellId(237), overgrowth = SpellId(71), steady = SpellId(700), graze = SpellId(701);

/// The blow at once, with all growths and nothing in its way.
private Damaged[] strike(World w, UnitId who = one, uint steps = 1)
{
    auto unit = &w.unit(who);
    unit.cooldowns = null;
    unit.globalCooldownEnds = w.now;
    unit.powers[Power.growths].parts = 4 * powerUnit;
    foreach (_; 0 .. 3)
        trigger(w, *unit, SpellId(228), who);
    return play(w, steps, use(who, impale.value));
}

private float gone(const World w, UnitId who, Vec3 from)
{
    return length(w.unit(who).body_.position - from);
}

unittest // Impale throws 5 yards. For eight seconds, counted from the throw, its damage is the same and nothing moves, and both sides see it. Then it throws again.
{
    auto w = given(melee, null, weaponCaster);
    auto foe = &w.unit(two);
    const first = foe.body_.position;
    const blow = strike(w).filter!(hit => hit.spell == impale).map!(hit => hit.amount).array;
    const began = w.now;
    assert(blow == [46_800] && has(w, two, steady) && foe.body_.travel.forced);
    play(w, 20);
    assert(abs(gone(w, two, first) - 5) < 0.001);

    w.unit(one).body_.position = foe.body_.position - Vec3(3, 0, 0);
    const stands = foe.body_.position;
    assert(strike(w).filter!(hit => hit.spell == impale).map!(hit => hit.amount).array == blow);        // the great blow stays what it is
    assert(eventsOf!SpellTriggered(w).canFind(SpellTriggered(two, steady, one)));                       // the ground holds, for everybody to see
    play(w, 20);
    assert(foe.body_.position == stands);
    play(w, cast(uint)(480 - (w.now - began).count - 1));
    assert(has(w, two, steady));
    play(w, 2);
    assert(!has(w, two, steady));
    strike(w, one, 20);
    assert(abs(gone(w, two, stands) - 5) < 0.001 && has(w, two, steady));
}

unittest // One protection for all throws and pulls of all enemies: after Impale neither Chain nor the pull inside Collapse moves them, and both still hurt.
{
    auto w = given(melee, null, weaponCaster);
    const chainer = w.spawn(hunter, 80, 0, Body(Vec3(-12, -3, 0), 0));
    const mind = w.spawn(psychic, 80, 0, Body(Vec3(-12, 0, 0), 0));
    strike(w, one, 20);
    const stands = w.unit(two).body_.position;
    auto hits = play(w, 40, order(chainer, UseSpell(chain, two)));
    assert(hits.any!(hit => hit.spell == chain && hit.amount > 0) && w.unit(two).body_.position == stands);
    w.unit(mind).powers[Power.pressure].parts = 100 * powerUnit;
    w.unit(mind).body_.facing = 0;
    assert(whyNot(w, w.unit(mind), collapse, two, false) == CastFailure.none);
    hits = play(w, 100, order(mind, UseSpell(collapse, two)));
    assert(hits.any!(hit => hit.target == two && hit.source == mind && hit.amount > 0), text(hits));
    assert(w.unit(two).body_.position == stands);
    assert(!hasAura(w, w.unit(two), AuraKind.unmoved));
}

unittest // One's own Dash and a friend's Pull are never held back.
{
    auto w = given(melee, null, weaponCaster);
    const friend = w.spawn(support, 80, 1, Body(Vec3(-12, -3, 0), 0));
    strike(w, one, 20);
    assert(has(w, two, steady));
    auto from = w.unit(two).body_.position;
    play(w, 20, order(two, UseSpell(dash, UnitId.init, 1, 0, MoveInput(0, Flags!Button(Button.back), PI))));
    assert(abs(gone(w, two, from) - 8) < 0.01, text(gone(w, two, from)));
    w.unit(two).body_.position = Vec3(0, -3, 0);
    from = w.unit(two).body_.position;
    assert(whyNot(w, w.unit(friend), pull, two, false) == CastFailure.none, text(whyNot(w, w.unit(friend), pull, two, false)));
    play(w, 40, order(friend, UseSpell(pull, two)));
    assert(gone(w, two, from) > 5);
}

unittest // What does nothing but move them is refused with a reason of its own, and costs nothing. A change of places protects like a throw.
{
    auto w = given(psychic, null, weaponCaster);
    w.unit(two).body_.position.x = 7;
    assert(whyNot(w, w.unit(one), swap, two, false) == CastFailure.none);
    play(w, 40, use(one, swap.value));
    assert(w.unit(one).body_.position.x == 7 && w.unit(two).body_.position.x == -3 && has(w, two, steady) && !has(w, one, steady));
    w.unit(one).cooldowns = null;
    w.unit(one).globalCooldownEnds = w.now;
    w.unit(one).body_.facing = PI;
    assert(whyNot(w, w.unit(one), swap, two, false) == CastFailure.standsFirm);
    play(w, 40, use(one, swap.value));
    assert(w.unit(one).body_.position.x == 7 && !w.unit(one).cooldowns.length);
}

unittest // A wall stuns whoever is thrown into it, once. During the protection there is no throw, and so no wall. Also for whoever stood against it from the beginning.
{
    foreach (near; [2f, 0f])
    {
        auto w = given(melee, null, weaponCaster);
        const wall = 22 - w.rules.movement.bodyRadius;
        w.unit(two).body_.position = Vec3(wall - near, 0, 0);
        w.unit(one).body_.position = Vec3(wall - near - 3, 0, 0);
        assert(strike(w, one, 12).any!(hit => hit.spell == wallHit) && hasAura(w, w.unit(two), AuraKind.stun), text(near));
        assert(has(w, two, steady));
        removeAuras(w, w.unit(two), AuraEnd.removed, (const ref aura) => aura.spell == wallHit);
        w.unit(one).body_.position = w.unit(two).body_.position - Vec3(3, 0, 0);
        assert(!strike(w, one, 12).any!(hit => hit.spell == wallHit) && !hasAura(w, w.unit(two), AuraKind.stun), text(near));
    }
}

unittest // Overgrowth pulls back whoever goes too far, once each. Somebody who is protected is pulled as soon as that is over, if it still runs.
{
    auto w = given(melee, null, weaponCaster);
    strike(w, one, 20);
    const began = w.now;
    w.unit(two).body_.position = w.unit(one).body_.position + Vec3(12, 0, 0);
    const stands = w.unit(two).body_.position;
    w.unit(one).cooldowns = null;
    w.unit(one).globalCooldownEnds = w.now;
    w.unit(one).powers[Power.strain].parts = 100 * powerUnit;
    play(w, 1, order(one, UseSpell(overgrowth)));
    assert(has(w, one, overgrowth));
    play(w, 400);
    assert(w.unit(two).body_.position == stands);
    foreach (_; 0 .. 120)
    {
        w.unit(one).powers[Power.strain].parts = 100 * powerUnit;
        play(w, 1);
    }
    assert(has(w, one, overgrowth) && gone(w, two, stands) > 5, text(w.now - began, " ", gone(w, two, stands)));
}

/// Bone Forest with these three around it, pressed with that target. Who is stunned, and who is slowed.
private World grown(UnitId target, float[3] away)
{
    auto w = given(melee, null, weaponCaster);
    w.spawn(weaponCaster, 80, 1, Body(Vec3.init, PI));
    w.spawn(weaponCaster, 80, 1, Body(Vec3.init, PI));
    foreach (i, far; away)
        w.unit(UnitId(cast(uint) i + 2)).body_.position = w.unit(one).body_.position + Vec3(i == 0 ? far : 0, i == 1 ? far : i == 2 ? -far : 0, 0);
    const hits = play(w, 44, order(one, UseSpell(forest, target))).filter!(hit => hit.spell == bone || hit.spell == graze).array;
    foreach (hit; hits)
        assert(hit.amount == 15_600);           // the same for all: 15,000 x 1.04
    return w;
}

private bool[3] stunned(const World w)
{
    return [2, 3, 4].map!(id => has(w, UnitId(id), bone)).array[0 .. 3];
}

private bool[3] slowed(const World w)
{
    return [2, 3, 4].map!(id => has(w, UnitId(id), graze)).array[0 .. 3];
}

unittest // Bone Forest hurts all of them, stuns the target and slows the rest by half for three seconds. Without a target inside it is whoever is nearest.
{
    auto w = grown(UnitId(3), [3, 9, 6]);
    assert(stunned(w) == [false, true, false] && slowed(w) == [true, false, true]);
    foreach (ref aura; w.unit(two).auras)
        if (aura.spell == graze)
            assert(aura.length == Ticks(174) && aura.effects.any!(e => e.amount == 50), text(aura));
    foreach (target; [UnitId.init, UnitId(4)])
    {
        w = grown(target, [5, 3, 12]);          // the third stands outside
        assert(stunned(w) == [false, true, false] && slowed(w) == [true, false, false], text(target));
    }
    w = grown(two, [3, 12, 12]);
    assert(stunned(w) == [true, false, false] && slowed(w) == [false, false, false]);
}

unittest // One still steps out of the bones behind any target among them, and a great blow counts double on the stunned one only.
{
    auto w = grown(UnitId(3), [6, 6, 12]);
    const at = w.unit(two).body_.position;
    play(w, 1, order(one, UseSpell(forest, two)));
    assert(abs(w.unit(one).body_.position.x - at.x - 2) < 0.01);
    w.unit(one).body_.position = at - Vec3(3, 0, 0);
    w.unit(one).body_.facing = 0;
    assert(strike(w).filter!(hit => hit.spell == impale).map!(hit => hit.amount).array == [46_800]);

    w = grown(two, [3, 6, 12]);
    assert(strike(w).filter!(hit => hit.spell == impale).map!(hit => hit.amount).array == [93_600]);
}
