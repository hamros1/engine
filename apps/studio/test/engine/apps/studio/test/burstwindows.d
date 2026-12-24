/// The ultimates of the seven damage specs open a window of more damage every 60 s. PLANS.md, section 47.
module engine.apps.studio.test.burstwindows;

import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.livingweapon : duel, order, play;
import engine.assets.content : Content;
import engine.core.random : Random;
import engine.game.auras : hasAura;
import engine.game.defs;
import engine.game.forms : baseOf;
import engine.game.modifiers : damageDoneFactor;
import engine.game.powers : gain;
import engine.game.step;
import engine.game.unit : UnitId;
import std.conv : text;
import std.math : isClose;

private enum one = UnitId(1), two = UnitId(2);
private enum overgrowth = SpellId(71), core = SpellId(72), overdrive = SpellId(103), crash = SpellId(127), blade = SpellId(137), domain = SpellId(145),
    collapse = SpellId(155), lastBite = SpellId(240);

unittest // Each of the seven and every form of it waits 60 s. Only Last Bite, which ends its own window, does not.
{
    auto w = duel(ClassId(3), 1, ClassId(5));
    int forms;
    foreach (button; [overgrowth, core, overdrive, crash, blade, domain, collapse])
        foreach (ref row; w.rules.tables.spells)
            if (baseOf(row) == button && row.id != lastBite)
            {
                assert(row.cooldownMs == 60_000 && !row.flags.has(SpellFlag.ownCooldown), text(row.id));
                forms++;
            }
    assert(forms == 13, text(forms));       // three more of Domain and three of Collapse
    assert(w.rules.spell(lastBite).flags.has(SpellFlag.ownCooldown) && !w.rules.spell(lastBite).cooldownMs);
}

unittest // Overdrive, Overgrowth and Cursed Blade: half as much damage again, whatever the kind.
{
    foreach (class_, spell; [5: overdrive, 3: overgrowth, 8: blade])
    {
        auto w = duel(ClassId(class_), 1, ClassId(5));
        const before = damageDoneFactor(w.rules, w.unit(one), Schools(School.physical));
        gain(w, w.unit(one), w.rules.spell(spell).power, 100);
        play(w, 1, order(one, UseSpell(spell, one)));
        assert(isClose(damageDoneFactor(w.rules, w.unit(one), Schools(School.physical)), before * 1.5), text(class_));
    }
}
