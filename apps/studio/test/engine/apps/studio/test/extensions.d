/// Anchor, Devour and Half Mask, the first three extensions of the living weapon's melee, on the real rows. Worked out by hand.
module engine.apps.studio.test.extensions;

import engine.apps.studio.test.given : eventsOf, given, has;
import engine.apps.studio.test.livingweapon : order, play, use;
import engine.apps.studio.test.tooltips : tipsOf;
import engine.core.flags : Flags;
import engine.core.math : Vec3;
import engine.core.time : Tick, Ticks;
import engine.game.auras : hasAura;
import engine.game.cast_ : cooldownEnds, timesOf, whyNot, whyUnusable;
import engine.game.control : Button, MoveInput;
import engine.game.defs;
import engine.game.events;
import engine.game.forms : current;
import engine.game.modifiers : damageDoneFactor;
import engine.game.powers : gain;
import engine.game.step : Move, step, StopAttack, UseSpell;
import engine.game.unit;
import engine.game.uses : stored;
import engine.game.world : World;
import std.algorithm : canFind;
import std.conv : text;
import std.math : abs, isClose, PI;

private enum melee = ClassId(3), caster = ClassId(4);
private enum one = UnitId(1), two = UnitId(2);
private enum slash = SpellId(53), impale = SpellId(55), lash = SpellId(57), lunge = SpellId(68), overgrowth = SpellId(71), fed = SpellId(200), lastBite = SpellId(240);
private enum anchor = SpellId(443), devour = SpellId(425), mask = SpellId(444);

private UseSpell ahead(float facing = 0, Flags!Button keys = Flags!Button.init)
{
    return UseSpell(lunge, UnitId.init, 1, 0, MoveInput(0, keys, facing));
}

unittest // Anchor: 24.6 yards to the wall in 33 steps at 45 yards a second, for the one use. From further than 25 nothing happens, and it costs nothing.
{
    auto w = given(melee, [anchor], caster);
    const wall = 22 - w.rules.movement.bodyRadius;
    step(w, [order(one, ahead)]);
    assert(w.unit(one).body_.travel.remaining > 0 && !stored(w.unit(one), w.rules.spell(lunge)).count);
    assert(isClose(w.unit(one).body_.position.x, -3 + 45 / 60f, 1e-4));       // no wait for a tendril
    play(w, 40);
    assert(!w.unit(one).body_.travel.remaining && abs(w.unit(one).body_.position.x - wall) < 0.05, text(w.unit(one).body_.position.x));
    assert(!w.unit(two).auras.canFind!(a => a.spell == lunge));

    w = given(melee, [anchor], caster);
    w.unit(one).body_.position.x = wall - 25.1f;
    step(w, [order(one, ahead)]);
    assert(w.eventsOf!CastFailed[0].reason == CastFailure.cannotMove && stored(w.unit(one), w.rules.spell(lunge)).count == 1);
    w.unit(one).body_.position.x = wall - 24.9f;
    step(w, [order(one, ahead)]);
    assert(w.unit(one).body_.travel.remaining > 0);

    // The way that one runs counts before the way that one looks.
    w = given(melee, [anchor], caster);
    w.unit(one).body_.position = Vec3(wall - 24.9f, -3, 0);
    step(w, [order(one, ahead(PI, Flags!Button(Button.back)))]);
    assert(w.unit(one).body_.travel.velocity.x > 44.9f);

    // Without the extension a Lunge at nobody is refused as before.
    w = given(melee, null, caster);
    step(w, [order(one, ahead)]);
    assert(w.eventsOf!CastFailed[0].reason == CastFailure.noTarget && !w.unit(one).body_.travel.remaining);
}

unittest // On an enemy it is the old Lunge, and only the hold is gone. Out of reach it does not turn into the other one.
{
    foreach (extended; [false, true])
    {
        auto w = given(melee, extended ? [anchor] : null, caster);
        w.unit(one).body_.position.x = -15;
        step(w, [order(one, UseSpell(lunge, two))]);
        assert(isClose(w.unit(one).body_.travel.velocity.x, 42) && w.unit(one).body_.travel.wait);
        play(w, 12);
        assert(hasAura(w, w.unit(two), AuraKind.hold) == !extended);
        play(w, 60);
        assert(w.unit(one).body_.position.x > -4 && !hasAura(w, w.unit(two), AuraKind.hold));
    }
    auto w = given(melee, [anchor], caster);
    w.unit(two).body_.position.x = 23;
    w.unit(one).body_.position.x = -3;
    assert(whyNot(w, w.unit(one), lunge, two, false) == CastFailure.outOfRange);
}

unittest // Whoever is stunned or held to the ground goes nowhere.
{
    import engine.game.launch : trigger;
    auto w = given(melee, [anchor], caster);
    trigger(w, w.unit(two), SpellId(61), one);
    step(w, [order(one, ahead)]);
    assert(w.eventsOf!CastFailed[0].reason == CastFailure.stunned);
}

private World bitten(const SpellId[] extension)
{
    auto w = given(melee, extension, caster);
    w.unit(one).powers[Power.growths].parts = powerUnit;
    w.unit(one).powers[Power.strain] = PowerPool.init;
    play(w, 1, order(one, UseSpell(lash, two)), order(one, StopAttack()));
    assert(has(w, two, lash) && !w.unit(one).powers[Power.growths].whole);
    return w;
}

private long away(const World w, Tick since)
{
    return (cooldownEnds(w, w.unit(one), w.rules.spell(lash)) - since).count;
}

unittest // Devour: the eaten Shard fills four Growths instead of one, and gives 20 Strain, 6% less with a Spirit of 2. No quick Impale. The cooldown stays 10 s.
{
    foreach (extended; [false, true])
    {
        auto w = bitten(extended ? [devour] : null);
        const began = w.now;
        play(w, 1, use(two, 65));
        assert(!has(w, two, lash) && !w.projectiles.length);
        const growths = w.unit(one).powers[Power.growths].parts / double(powerUnit);
        assert(extended ? growths == 4 : growths >= 1 && growths < 1.2, text(growths));
        assert(isClose(w.unit(one).powers[Power.strain].parts / double(powerUnit), extended ? 18.8 : 0, 1e-6, 1e-3));
        assert(has(w, one, fed) == !extended);
        assert(timesOf(w, w.unit(one), w.rules.spell(impale)).castMs == (extended ? 1590 : 0));
        assert(away(w, began) == 600);
    }
}

unittest // If it eats nothing, Lash is away 15 s instead of 10: after its 3 s, when it is torn loose, and when its enemy dies.
{
    foreach (extended; [false, true])
        foreach (end; ["runs out", "torn", "dies"])
        {
            auto w = bitten(extended ? [devour] : null);
            const began = w.now;
            if (end == "torn")
                w.unit(two).body_.position.x = w.unit(one).body_.position.x + 12.1f;
            if (end == "dies")
            {
                import engine.game.launch : trigger;
                w.unit(two).health = 1;
                trigger(w, w.unit(one), slash, two);
            }
            play(w, end == "runs out" ? 180 : 1);
            assert(!has(w, two, lash) && !has(w, one, fed), end);
            assert(away(w, began) == (extended ? 900 : 600), text(end, " ", away(w, began)));
        }
}

unittest // While Overgrowth burns, Strain comes only from blood, so a meal gives the Growths and no Strain.
{
    auto w = bitten([devour]);
    gain(w, w.unit(one), Power.strain, 120);
    play(w, 1, order(one, UseSpell(overgrowth, one)));
    const before = w.unit(one).powers[Power.strain].parts;
    play(w, 1, use(two, 65));
    assert(w.unit(one).powers[Power.growths].whole == 4 && w.unit(one).powers[Power.strain].parts < before);
}

unittest // Half Mask: refused at 49, ready at 50 and costs them. 50% more damage for exactly 300 steps.
{
    auto w = given(melee, [mask], caster);
    auto pool = &w.unit(one).powers[Power.strain];
    *pool = PowerPool.init;
    pool.parts = 49 * powerUnit;
    assert(whyUnusable(w, w.unit(one), overgrowth) == CastFailure.notEnoughPower);
    pool.parts = 50 * powerUnit;
    assert(whyUnusable(w, w.unit(one), overgrowth) == CastFailure.none);
    play(w, 1, order(one, UseSpell(overgrowth, one)));
    assert(!pool.whole && has(w, one, overgrowth));
    Schools physical;
    physical.add(School.physical);
    assert(isClose(damageDoneFactor(w.rules, w.unit(one), physical), 1.04 * 1.5));
    assert(!hasAura(w, w.unit(one), AuraKind.burns) && hasAura(w, w.unit(one), AuraKind.periodicTrigger));
    assert(current(w, w.unit(one), overgrowth) == overgrowth && whyNot(w, w.unit(one), lastBite, two, false) == CastFailure.unknownSpell);
    play(w, 299);
    assert(has(w, one, overgrowth));
    play(w, 1);
    assert(!has(w, one, overgrowth));
}

unittest // Blood does not feed it and nothing drains it: a Slash gives what a Slash always gives, and that makes it no longer.
{
    double strainOf(bool masked)
    {
        auto w = given(melee, masked ? [mask] : null, caster);
        w.unit(one).powers[Power.strain] = PowerPool.init;
        if (masked)
        {
            gain(w, w.unit(one), Power.strain, 60);
            w.unit(one).powers[Power.strain].parts = 50 * powerUnit;
            play(w, 1, order(one, UseSpell(overgrowth, one)));
            play(w, 100);
        }
        Tick ends()
        {
            foreach (ref aura; w.unit(one).auras)
                if (aura.spell == overgrowth)
                    return aura.ends;
            return Tick.init;
        }
        const before = ends;
        play(w, 1, use(one, 53), order(one, StopAttack()));
        assert(ends == before && has(w, one, overgrowth) == masked);
        return w.unit(one).powers[Power.strain].parts / double(powerUnit);
    }
    assert(strainOf(false) > 0 && isClose(strainOf(true), strainOf(false) * 1.5, 1e-3), text(strainOf(true), " ", strainOf(false)));
}

unittest // Ready again after 30 s, 1,800 steps. A second use then pays another 50 and brings its own five seconds, on top of what is left, as with every Overgrowth.
{
    auto w = given(melee, [mask], caster);
    w.unit(one).powers[Power.strain].parts = 100 * powerUnit;
    play(w, 1, order(one, UseSpell(overgrowth, one)));
    const began = w.now;
    play(w, 120);
    assert(whyNot(w, w.unit(one), overgrowth, one, false) == CastFailure.cooldown);
    assert(cooldownEnds(w, w.unit(one), w.rules.spell(overgrowth)) == began + Ticks(1800));
    w.unit(one).cooldowns = null;
    play(w, 1, order(one, UseSpell(overgrowth, one)));
    assert(!w.unit(one).powers[Power.strain].whole && w.unit(one).auras[$ - 1].ends - began == Ticks(600), text((w.unit(one).auras[$ - 1].ends - began).count));
}

unittest // The buttons say what they do for whoever has the extension, and what they did for everybody else.
{
    foreach (extended; [false, true])
    {
        auto w = given(melee, extended ? [anchor, devour, mask] : null, caster);
        auto tips = tipsOf(w);
        bool says(SpellId id, string part) => tips.buttonTooltip(w, one, id).description.canFind(part);
        assert(says(lunge, "holds the enemy in place while you leap") == !extended);
        assert(says(lunge, "Without a target it pulls you to the wall or pillar in front of you, up to 25 yards away.") == extended);
        assert(says(lash, "You get a Growth back, and your next Impale needs no wind-up.") == !extended);
        assert(says(lash, "That fills all your Growths and gives 20 Strain. If it eats nothing, it is away 5 seconds longer.") == extended);
        assert(says(overgrowth, "Lasts 5 seconds, and blood does not feed it.") == extended);
        assert(says(overgrowth, "10 Strain runs out every second") == !extended && says(overgrowth, "Lasts 20 seconds at most.") == !extended && says(overgrowth, "Last Bite") == !extended);
        assert(tips.buttonTooltip(w, one, overgrowth).cost == (extended ? "50 Strain" : "100 Strain"));
        foreach (id; [lunge, lash, overgrowth])
            assert(!says(id, "[") && !says(id, "]") && !says(id, "  "), tips.buttonTooltip(w, one, id).description);

        w.unit(one).powers[Power.strain].parts = 100 * powerUnit;
        play(w, 1, order(one, UseSpell(overgrowth, one)));
        assert(tips.auraTooltip(w, w.unit(one).auras[$ - 1]).description == (extended ? "Dealing 50% more damage and taking 20% more damage."
            : "Dealing 50% more damage and taking 20% more damage, for as long as it is fed."));
    }
    auto w = given(melee, [anchor, devour, mask], caster);
    auto tips = tipsOf(w);
    string text_(uint id) => tips.buttonTooltip(w, one, SpellId(id)).description;
    assert(text_(443).canFind("up to 25 yards away. On an enemy it no longer holds them"));
    assert(text_(425) == "What Lash eats fills all your Growths and gives 20 Strain. It gives no Impale without wind-up. If it eats nothing, Lash is away 5 seconds longer.");
    assert(text_(444) == "Overgrowth is ready from 50 Strain and costs 50. It is ready again 30 seconds sooner. It lasts 5 seconds and no longer: blood does not feed it, and there is no Last Bite.");
}

unittest // Rows that contradict each other: an anchor for a Dash, one that goes nowhere, hunger without a bite and a row that is not there.
{
    import engine.assets.content : Content;
    import engine.game.rules : Rules, RulesException;
    import std.exception : assertThrown;

    foreach (mode; ["for a dash", "nowhere", "no bite", "no row"])
    {
        auto tables = Content.named("../..", "free").load!Tables;
        TagId[] dashes;
        foreach (ref row; tables.spells)
            if (row.id == SpellId(70))
                dashes = row.tags.dup;
        foreach (ref row; tables.effects)
        {
            if (mode == "for a dash" && row.aura == AuraKind.anchors) row.affects = dashes;
            if (mode == "nowhere" && row.aura == AuraKind.anchors) row.travelDistance = 0;
            if (mode == "no bite" && row.aura == AuraKind.hungers) row.affects = dashes;
            if (mode == "no row" && row.property == SpellProperty.effect2) row.property = SpellProperty.effect4;
        }
        assertThrown!RulesException(new Rules(tables), mode);
    }
}
