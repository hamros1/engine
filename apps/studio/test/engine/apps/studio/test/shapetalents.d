/// The talents of the living weapon's melee, on the real rows. Worked out by hand.
module engine.apps.studio.test.shapetalents;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.apps.studio.test.shapes;
import engine.apps.studio.test.talents : with_;
import engine.core.flags : Flags;
import engine.core.math : Vec3;
import engine.core.time : Tick;
import engine.game.auras : hasAura;
import engine.game.cast_ : whyNot;
import engine.game.control : Button, MoveInput;
import engine.game.defs;
import engine.game.events;
import engine.game.launch : trigger;
import engine.game.space : limitsOf;
import engine.game.step : ChooseTalent, StopAttack, UseSpell;
import engine.game.unit;
import std.algorithm : filter, map;
import std.array : array;
import std.conv : text;
import std.math : abs, PI;

private enum cuts = SpellId(241), vein = SpellId(242), limb = SpellId(243), thorns = SpellId(244), thorn = SpellId(245), half = SpellId(246);

unittest // Flying Cuts: three of 12,000 within 30 yards. One enemy gets all of them, and two share.
{
    auto w = with_(weapon, cuts, caster);
    w.unit(two).body_.position.x = 9;
    assert(amounts(w, 60, cuts, cuts) == [12_480, 12_480, 12_480]);
    w = duel(weapon);
    const third = w.spawn(caster, 80, 1, Body(Vec3(3, 1, 0), PI));
    w.now = Tick(2400);
    play(w, 1, order(one, ChooseTalent(TalentId(23))));
    amounts(w, 60, cuts, cuts);
    assert(w.unit(two).health == 300_000 - 24_960 && w.unit(third).health == 300_000 - 12_480);
}

unittest // Open Vein: who bleeds from us and dashes suffers Rupture. Walking does nothing, and neither does bleeding without the talent.
{
    foreach (has; [true, false])
    {
        auto w = with_(weapon, has ? vein : cuts, caster);
        trigger(w, w.unit(one), rend, two);
        const health = w.unit(two).health;
        play(w, 1);
        const hits = play(w, 3, order(two, UseSpell(SpellId(70), UnitId.init, 1, 0, MoveInput(0, Flags!Button(Button.left), 0)))).filter!(h => h.spell == rupture).array;
        assert(hits.length == (has ? 1 : 0) && (!has || hits[0].amount == 24_336), text(hits));
        assert(hasAura(w, w.unit(two), AuraKind.periodicDamage) == !has);
    }
}

unittest // Severed Limb lies where its owner stood, and holds the first enemy who comes within 2 yards.
{
    auto w = with_(weapon, limb, caster);
    w.unit(two).body_.position.x = 3;
    play(w, 1, order(one, UseSpell(limb)));
    play(w, 120);
    assert(!limitsOf(w, w.unit(two)).held && w.zones.length == 1);
    w.unit(two).body_.position.x = -2;
    play(w, 2);
    assert(limitsOf(w, w.unit(two)).held && !w.zones.length);
}

unittest // Thorns: 6,000 for each blow from close by while Harden holds. Nothing for one from afar, and nothing without Harden.
{
    foreach (mode; ["close", "far", "bare"])
    {
        auto w = with_(weapon, thorns, caster);
        w.unit(two).body_.position.x = mode == "far" ? 9 : 0;
        if (mode != "bare")
            play(w, 1, order(one, UseSpell(harden)));
        const hits = play(w, 40, use(two, 65)).filter!(h => h.spell == thorn).map!(h => h.amount).array;     // Shard
        assert(hits == (mode == "close" ? [6240] : []), text(mode, hits));
    }
}

unittest // Half Monster: all Strain, for 5 s of blows that need no wind-up and cannot be avoided, and 30% faster.
{
    auto w = with_(weapon, half, caster);
    const before = limitsOf(w, w.unit(one)).forward;
    w.unit(one).powers[Power.strain].parts = 49 * powerUnit;
    assert(whyNot(w, w.unit(one), half, UnitId.init, false) == CastFailure.notEnoughPower);
    w.unit(one).powers[Power.strain].parts = 60 * powerUnit;
    play(w, 1, order(one, UseSpell(half)));
    assert(!w.unit(one).powers[Power.strain].whole && abs(limitsOf(w, w.unit(one)).forward - before - 0.3) < 0.001);
    assert(amounts(w, 1, impale, impale).length == 1);
    play(w, 299);
    assert(!has(w, one, half));
}
