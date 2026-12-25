/// The blade of light, on the real rows.
module engine.apps.studio.test.bladelight;

import engine.apps.studio.tables : LookTables, visualsOf;
import engine.apps.studio.test.effects : armed;
import engine.assets.content : Content;
import engine.client.view.bladelight : stopped;
import engine.client.view.kits : Kind;
import engine.client.view.stage : Stage;
import engine.client.view.visuals : Visuals;
import engine.game.events : Damaged, Outcome;
import engine.game.unit : UnitId;
import std.algorithm : all, any, filter;
import std.conv : text;

unittest // Where a defence stops it, on whoever stopped it: 7,000 of 13,000 absorbed is more than half, 6,000 is not. A miss, a dodge and a tick show nothing
{
    static struct Case { Outcome outcome; int amount, absorbed; bool shows; }
    const looks = Content.named("../..", "free").load!LookTables;
    auto fighter = armed();
    foreach (ref row; looks.spellVisuals.filter!(row => row.stopped))
        foreach (one; [Case(Outcome.hit, 13_000, 0, false), Case(Outcome.hit, 0, 13_000, true), Case(Outcome.critical, 6000, 7000, true),
            Case(Outcome.hit, 7000, 6000, false), Case(Outcome.parry, 0, 0, true), Case(Outcome.countered, 0, 0, true), Case(Outcome.immune, 0, 0, true),
            Case(Outcome.miss, 0, 0, false), Case(Outcome.dodge, 0, 0, false)])
        {
            auto stage = new Stage(looks.weaponMotions, looks.spellMotions);
            stage.add(fighter.look, 0);
            stage.add(fighter.look, 0);
            auto fx = new Visuals(visualsOf(looks), stage, UnitId(1), 2);
            Damaged hit = {source: UnitId(1), target: UnitId(2), spell: row.spell, outcome: one.outcome, amount: one.amount, absorbed: one.absorbed};
            stopped(fx, hit);
            assert((fx.active.length > 0) == one.shows && fx.active.all!(v => v.owner == UnitId(2)), text(one));
            hit.periodic = true;
            fx.active = null;
            stopped(fx, hit);
            assert(!fx.active.length);
        }
}

unittest // Only what passes within 0.6 s lights its surroundings, and no wind-up and no state does. Whoever sees a blade strike has seen it in the wind-up, if there is one
{
    const looks = Content.named("../..", "free").load!LookTables;
    bool holds(uint kit, Kind kind) { return kit && looks.kitEffects.any!(row => row.kit == kit && row.kind == kind); }
    foreach (ref spell; looks.spellVisuals)
    {
        assert(!looks.kitEffects.any!(row => row.lights > 0 && row.kit && (row.kit == spell.aim || row.kit == spell.state)), text(spell.spell));
        assert(!spell.aim || !holds(spell.launch, Kind.blade) || holds(spell.aim, Kind.blade), text(spell.spell));
    }
    foreach (ref row; looks.kitEffects.filter!(row => row.lights > 0))
        assert(row.durationMs && row.durationMs <= 600, text(row.id));
}
