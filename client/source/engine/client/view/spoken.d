/// What a fight says in words and numbers: the frames, the banner, and what flies up from a blow.
module engine.client.view.spoken;

import engine.client.banner : Mood;
import engine.client.figures : figure;
import engine.client.held : endsEarly, isOnCard;
import engine.client.view.presentation : Presentation;
import engine.core.time : fromMs;
import engine.game.defs : SpellFlag, SpellId, Stat;
import engine.game.events;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.uimodel.views : CastEnd, FrameOf;
import std.algorithm : max;
import std.conv : text;
import std.sumtype : match;

/// Of the frames, the banner and what one is told in red.
void describe(Presentation shown, const ref GameEvent event, UnitId target, UnitId focus)
{
    void ended(UnitId caster, CastEnd how)
    {
        foreach (i, unit; [shown.own, target, focus])
            if (caster == unit)
                shown.hud.castEnded(cast(FrameOf) i, how);
        shown.hud.unitCastEnded(caster.value, how);
    }

    event.match!(
        (const CastFailed failed) {
            if (failed.caster == shown.own)
                shown.hud.error(shown.looks.textOf(failed.reason, shown.world.rules.spell(failed.spell).power));
        },
        (const CastLaunched done) {
            if (!shown.world.rules.spell(done.spell).flags.has(SpellFlag.keepsCast))
                ended(done.caster, CastEnd.launched);
        },
        (const CastStopped stopped) => ended(stopped.caster, CastEnd.interrupted),
        (const Healed result) {
            if (!result.amount)
                return;
            if (result.target == shown.own)
                shown.hud.struck(text("+", figure(result.amount)), result.outcome == Outcome.critical, true);
            else if (result.source == shown.own)
                shown.hud.healed(shown.headOf(result.target), result.amount, percentOf(shown.world, result.target, result.amount), result.outcome == Outcome.critical);
        },
        (const AuraApplied aura) {
            enum news = 500;        // ours, ms: a word that is older was told before its bearer went out of sight
            foreach (ref worn; shown.world.unit(aura.target).auras)
                if (worn.spell == aura.spell && worn.caster == aura.caster && shown.world.now - (worn.ends - worn.length) < fromMs(news))
                    return shout(shown, aura.spell, aura.caster, aura.target, Mood.order);
        },
        (const AuraRemoved aura) {
            if (endsEarly(shown.world.rules, aura))
                shout(shown, aura.spell, aura.caster, aura.target, Mood.broken);
        },
        (const _) {},
    );
}

/// Only the two whom it concerns. Whoever is held reads it on the card instead, which hides no enemy.
private void shout(Presentation shown, SpellId spell, UnitId caster, UnitId target, Mood mood)
{
    const look = shown.looks.spell(spell);
    if (look && look.shout && (caster == shown.own || target == shown.own && !isOnCard(shown.world.rules, spell)))
        shown.say(look.title, mood);
}

/// What the player did flies up over whoever got it, and what they took shows over the star in their frame.
package void flyUp(Presentation shown, const ref Damaged result)
{
    const absorbed = result.outcome.landed && result.amount + result.overkill == 0 && result.absorbed > 0;
    const isNumber = result.outcome.landed && !absorbed, critical = isNumber && result.outcome == Outcome.critical;
    const what = isNumber ? figure(result.amount + result.overkill) : shown.looks.textOf(result.outcome, absorbed);
    // The blow that kills is always a great one. Ours.
    const percent = isNumber ? max(result.overkill > 0 || !shown.world.unit(result.target).alive ? 10 : 0, percentOf(shown.world, result.target, result.amount + result.overkill)) : 0;
    if (result.target == shown.own)
        shown.hud.struck(what, critical);
    else if (result.source == shown.own)
        shown.hud.number(shown.headOf(result.target), what, isNumber && result.spell ? "spellDamage" : "white", percent, critical);
}

private float percentOf(const World world, UnitId id, int amount) { return 100.0f * amount / max(1, world.unit(id).stat(Stat.maxHealth)); }
