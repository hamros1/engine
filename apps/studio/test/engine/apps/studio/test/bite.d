/// Lash, the bite that eats the next spell, on the real rows. Worked out by hand.
module engine.apps.studio.test.bite;

import engine.apps.studio.test.livingweapon : duel, order, play, use;
import engine.core.math : Vec3;
import engine.core.flags : Flags;
import engine.game.auras : hasAura;
import engine.game.cast_ : timesOf;
import engine.game.control : Button, MoveInput;
import engine.game.defs;
import engine.game.events;
import engine.game.powers : gain;
import engine.game.step : StopAttack, UseSpell;
import engine.game.unit;
import engine.game.uses : stored;
import engine.game.world : World;
import std.algorithm : any, count;
import std.sumtype : match;

private enum weapon = ClassId(3), caster = ClassId(4);
private enum one = UnitId(1), two = UnitId(2);
private enum impale = SpellId(55), lash = SpellId(57), beam = SpellId(59), harden = SpellId(62), shard = SpellId(65), dash = SpellId(70), fed = SpellId(200);

private bool has(World w, UnitId who, SpellId spell) => w.unit(who).auras.any!(a => a.spell == spell);

/// Two yards apart, and the first has bitten.
private World bitten()
{
    auto w = duel(weapon, 1, caster);
    w.unit(one).body_.position = Vec3(-1, -3, 0);
    w.unit(two).body_.position = Vec3(1, -3, 0);
    play(w, 1, order(one, UseSpell(lash, two)), order(one, StopAttack()));
    assert(has(w, two, lash) && !has(w, one, fed) && w.unit(one).powers[Power.growths].whole == 3);
    return w;
}

unittest // The next Shard never leaves, and costs its use of three, its Growth and the global cooldown. The one after it flies.
{
    auto w = bitten();
    const growths = w.unit(two).powers[Power.growths].whole;
    play(w, 1, use(two, shard.value));
    bool told, launched;
    foreach (ref event; w.events)
        event.match!((const CastFailed e) { told |= e.reason == CastFailure.eaten; }, (const CastLaunched e) { launched |= e.caster == two; }, (const _) {});
    assert(told && !launched && !w.projectiles.length);
    assert(w.unit(two).powers[Power.growths].whole == growths - 1 && stored(w.unit(two), w.rules.spell(shard)).count == 2);
    assert(w.unit(two).globalCooldownEnds > w.now && !has(w, two, lash));
    // Three Growths and one back. Impale without its wind-up, once.
    assert(w.unit(one).powers[Power.growths].whole == 4 && has(w, one, fed));
    assert(!timesOf(w, w.unit(one), w.rules.spell(impale)).castMs);
    const hits = play(w, 1, order(one, UseSpell(impale, two)), order(one, StopAttack()));
    assert(hits.count!(h => h.spell == impale) == 1 && !has(w, one, fed));
    assert(timesOf(w, w.unit(one), w.rules.spell(impale)).castMs == 1590);
    play(w, 75);
    play(w, 1, use(two, shard.value));
    assert(w.projectiles.length == 1);
}

unittest // Harden and Dash are not eaten, and the bite stays for what comes after them.
{
    foreach (escape; [harden, dash])
    {
        auto w = bitten();
        play(w, 1, order(two, UseSpell(escape, one, 1, 0, MoveInput(0, Flags!Button(Button.left), 0))));
        bool launched;
        foreach (ref event; w.events)
            event.match!((const CastLaunched e) { launched |= e.spell == escape; }, (const _) {});
        assert(launched && has(w, two, lash) && !has(w, one, fed));
    }
}

unittest // It holds for three seconds, 180 steps, and up to 12 yards. Either end feeds nobody.
{
    auto w = bitten();
    play(w, 179, order(two, StopAttack()));
    assert(has(w, two, lash));
    play(w, 1);
    assert(!has(w, two, lash) && !has(w, one, fed));

    foreach (gap; [11.9f, 12.1f])
    {
        w = bitten();
        w.unit(two).body_.position.x = -1 + gap;
        play(w, 1);
        assert(has(w, two, lash) == (gap < 12) && !has(w, one, fed));
    }
}

unittest // Somebody who dies takes the bite along, and a dead biter lets go.
{
    auto w = bitten();
    w.unit(one).health = 0;
    w.unit(one).alive = false;
    play(w, 1);
    assert(!has(w, two, lash));
}

unittest // Rows that contradict each other: a bite that feeds nobody, luck without a prize, images that nobody can touch, blows kept by a shield that keeps nothing.
{
    import engine.assets.content : Content;
    import engine.game.rules : Rules, RulesException;
    import std.exception : assertThrown;

    foreach (mode; ["hungry", "endless", "no prize", "no touch", "nothing kept", "nowhere kept"])
    {
        auto tables = Content.named("../..", "free").load!Tables;
        foreach (ref row; tables.effects)
        {
            if (mode == "hungry" && row.aura == AuraKind.eats) row.triggerSpell = SpellId.init;
            if (mode == "endless" && row.aura == AuraKind.eats) row.snapsAt = 0;
            if (mode == "nothing kept" && row.aura == AuraKind.stores) row.min = row.max = 0;
            if (mode == "nowhere kept" && row.aura == AuraKind.stores) row.triggerSpell = fed;
        }
        foreach (ref row; tables.zones)
        {
            if (mode == "no prize" && row.luck) row.luckSpell = SpellId.init;
            if (mode == "no touch" && row.touchSpell) row.touchSpell = SpellId.init;
        }
        assertThrown!RulesException(new Rules(tables), mode);
    }
}
