/// What stands beside the player's own body, on the real rows: four fins for the heat, and a warning for the alarm and for the shutdown.
module engine.apps.studio.test.sides;

import engine.apps.studio.screen : looksOf;
import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.livingweapon : duel;
import engine.assets.content : Content;
import engine.client.sides : sidesOf;
import engine.core.math : Vec4;
import engine.game.defs;
import engine.game.powers : gain;
import engine.game.step;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.uimodel.views : SidesLook, SidesView, Warning;

private enum melee = ClassId(3), caster = ClassId(4), machine = ClassId(5);
private enum one = UnitId(1), two = UnitId(2);

unittest // At 100 the alarm for 120 steps. Nobody answers it, so then it is down for 120. The caster of the living weapon has its feathers
{
    const looks = looksOf(Content.named("../..", "free").load!LookTables);
    auto w = duel(machine, 5, caster);
    SidesView seen(UnitId who) { return sidesOf(w, w.unit(who), looks, 0.5f, Vec4(1, 1, 1, 1), two); }
    void run(int steps) { foreach (_; 0 .. steps) step(w, []); }

    assert(seen(one).look == SidesLook.fins && seen(one).share == 0.5f && seen(one).warning == Warning.none);
    assert(seen(two).look == SidesLook.feathers && seen(two).warning == Warning.none);
    gain(w, w.unit(one), Power.heat, 100);
    run(1);
    const alarm = seen(one);
    assert(alarm.warning == Warning.alarm && alarm.title == "ALARM" && alarm.total == 2 && alarm.left > 1.9f && alarm.left <= 2);
    run(125);
    assert(seen(one).warning == Warning.down && seen(one).title == "Shut down");
    run(125);
    assert(seen(one).warning == Warning.none);
    w.unit(one).alive = false;
    assert(seen(one) == SidesView.init);
}

unittest // The melee has its blade, and it is wild for as long as Overgrowth lasts
{
    import engine.game.unit : powerUnit;

    const looks = looksOf(Content.named("../..", "free").load!LookTables);
    auto w = duel(melee, 5, caster);
    SidesView seen() { return sidesOf(w, w.unit(one), looks, 0.75f, Vec4(1, 1, 1, 1), two); }
    assert(seen.look == SidesLook.blades && !seen.wild);
    w.unit(one).powers[Power.strain].parts = 100 * powerUnit;
    step(w, [Command(one, typeof(Command.action)(UseSpell(SpellId(71))))]);
    assert(seen.wild);
    foreach (_; 0 .. 700)
        step(w, []);
    assert(!seen.wild);
}

unittest // Two marks of five on the target are two charms, two of five pieces of rubble two stones, and 15,000 of 30,000 in a mirror half of its light. Awakened, all are large
{
    import engine.game.launch : trigger;
    import engine.game.unit : powerUnit;
    import std.math : abs;

    const looks = looksOf(Content.named("../..", "free").load!LookTables);
    SidesView seen(const World w, UnitId target = two) { return sidesOf(w, w.unit(one), looks, 0.75f, Vec4(1, 1, 1, 1), target); }

    auto w = duel(ClassId(9), 5, caster);
    assert(seen(w).look == SidesLook.charms && seen(w).share == 0 && !seen(w).awake);
    trigger(w, w.unit(one), SpellId(416), two);
    trigger(w, w.unit(one), SpellId(416), two);
    assert(abs(seen(w).share - 0.4f) < 1e-4 && seen(w, UnitId.init).share == 0);
    trigger(w, w.unit(one), SpellId(406), one);
    assert(seen(w).awake);

    w = duel(ClassId(10), 5, caster);
    w.unit(one).powers[Power.rubble].parts = 2 * powerUnit;
    assert(seen(w).look == SidesLook.stones && abs(seen(w).share - 0.4f) < 1e-4);

    w = duel(ClassId(12), 5, caster);
    assert(seen(w).look == SidesLook.mirrors && seen(w).share == 0);
    trigger(w, w.unit(one), SpellId(164), one);
    foreach (_; 0 .. 120)       // two seconds of blows into the shield
        step(w, [Command(two, typeof(Command.action)(StartAttack(one)))]);
    assert(seen(w).share > 0 && seen(w).share < 1);
}
