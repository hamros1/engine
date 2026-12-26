/// A cast bar is grey exactly when no interrupt stops the cast, as WoW's shield on it: on the target's frame, on the plate and on one's own bar.
module engine.apps.studio.test.shieldedcasts;

import engine.apps.studio.screen : hudOf, looksOf;
import engine.apps.studio.tables : barOf, LookTables;
import engine.apps.studio.test.livingweapon : duel, order, play;
import engine.assets.content : Content;
import engine.client.models : Models, PlateChoice;
import engine.core.time : Ticks;
import engine.game.defs;
import engine.game.effects : stops;
import engine.game.launch : trigger;
import engine.game.powers : gain;
import engine.game.step : UseSpell;
import engine.game.unit : UnitId;
import engine.uimodel.views : ScreenView;
import std.algorithm : canFind, sort;
import std.conv : text;
import std.math : abs;

private enum one = UnitId(1), two = UnitId(2);

unittest // Impale 1.5 s and Shock Palm 0.6 s are blows, and only a stun stops them. Pile Bunker 1 s and Beam 2 s an interrupt stops, and Wire while it is held
{
    static struct Case { uint class_, spell; bool shielded; }
    const content = Content.named("../..", "free");
    const rows = content.load!LookTables;
    foreach (known; [Case(3, 55, true), Case(5, 206, true), Case(5, 213, false), Case(4, 59, false), Case(7, 116, false)])
    {
        auto w = duel(ClassId(known.class_), 1, ClassId(3));
        auto models = new Models(looksOf(rows), hudOf(rows, content).colourNames, null, w);
        ScreenView seen(UnitId who, UnitId target)
        {
            const bar = barOf(rows, w.unit(who).class_);
            return models.view(w, who, target, UnitId.init, bar, PlateChoice(true, true, true));
        }
        if (known.spell == 206)
            gain(w, w.unit(one), Power.heat, 60);       // from 50 on it takes the place of Hamstring
        play(w, 5, order(one, UseSpell(SpellId(known.spell == 206 ? 100 : known.spell), two)));
        const from = seen(two, one), own = seen(one, two);
        assert(from.target.cast_.active && from.target.cast_.shielded == known.shielded, text(known, from.target.cast_));
        assert(from.plates.length == 1 && from.plates[0].cast_.active && from.plates[0].cast_.shielded == known.shielded, text(known));
        assert(own.player.cast_.active && own.player.cast_.shielded == known.shielded, text(known));
        assert(stops(w, w.rules.spell(SpellId(57)), w.unit(one)) != known.shielded, text(known));       // Lash, which interrupts
    }
}

unittest // Steady Armour keeps interrupts away while Harden holds. Beam is grey then for its caster and for a melee living weapon, whose Lash does nothing, and not for a curse caster, whose Silence ends it. Impale is grey for them too
{
    const content = Content.named("../..", "free");
    const rows = content.load!LookTables;
    foreach (armoured; [false, true])
        foreach (watcher; [ClassId(3), ClassId(9)])
        {
            auto w = duel(ClassId(4), 1, watcher);
            auto models = new Models(looksOf(rows), hudOf(rows, content).colourNames, null, w);
            bool grey(UnitId who, UnitId target)
            {
                const bar = barOf(rows, w.unit(who).class_), seen = models.view(w, who, target, UnitId.init, bar, PlateChoice(true, true, true));
                const cast_ = target ? seen.target.cast_ : seen.player.cast_;
                assert(cast_.active);
                assert(!target || seen.plates[0].cast_.shielded == cast_.shielded);
                return cast_.shielded;
            }
            if (armoured)
                trigger(w, w.unit(one), SpellId(87), one);
            play(w, 5, order(one, UseSpell(SpellId(62), one)));
            play(w, 5, order(one, UseSpell(SpellId(59), two)));
            const silences = watcher == ClassId(9);
            assert(grey(one, UnitId.init) == armoured && grey(two, one) == (armoured && !silences), text(armoured, " ", watcher));
            trigger(w, w.unit(two), SpellId(silences ? 142 : 57), one);
            play(w, 1);
            assert(w.unit(one).isCasting == (armoured && !silences), text(armoured, " ", watcher));
        }
    auto w = duel(ClassId(3), 1, ClassId(9));
    auto models = new Models(looksOf(rows), hudOf(rows, content).colourNames, null, w);
    const bar = barOf(rows, ClassId(9));
    play(w, 5, order(one, UseSpell(SpellId(55), two)));
    assert(models.view(w, two, one, UnitId.init, bar, PlateChoice(false)).target.cast_.shielded);
}

unittest // A great enemy's cast stands below its bar too: Cross of Light, 2.5 s, has 1.5 left after 1, and Needle Star of 0.7 s no interrupt stops. Then nothing
{
    const content = Content.named("../..", "free");
    const rows = content.load!LookTables;
    auto w = duel(ClassId(3), 1, ClassId(13));
    auto models = new Models(looksOf(rows), hudOf(rows, content).colourNames, null, w);
    const bar = barOf(rows, ClassId(3));
    auto top() { return models.view(w, one, UnitId.init, UnitId.init, bar, PlateChoice(false)).boss; }
    assert(top.there && !top.cast_.active);
    play(w, 1, order(two, UseSpell(SpellId(323), one)));
    play(w, 60);
    const cross = top.cast_;
    assert(cross.active && !cross.shielded && cross.name == "Cross of Light" && abs(cross.left - 1.5f) < 0.02f && cross.total == 2.5f, text(cross));
    play(w, 95);
    assert(!top.cast_.active);
    play(w, 60);
    play(w, 5, order(two, UseSpell(SpellId(325), one)));
    const star = top.cast_;
    assert(star.active && star.shielded && star.name == "Needle Star", text(star));
}

unittest // Which wind-ups of our ten specs no interrupt stops: Impale with Reap and Bore, which can take its place, and Shock Palm. And opening something, as in WoW
{
    const tables = Content.named("../..", "free").load!Tables;
    bool ofFoe(SpellId spell) { return tables.classSpells.canFind!(row => row.spell == spell && row.class_.value > 12); }
    uint[] closed;
    foreach (ref spell; tables.spells)
        if ((spell.castMs || spell.flags.has(SpellFlag.channelled)) && !spell.flags.has(SpellFlag.silenceable) && !ofFoe(spell.id))
            closed ~= spell.id.value;
    closed.sort;
    assert(closed == [55, 206, 234, 235, 336], text(closed));
}
