/// The blade of light, on the real rows.
module engine.apps.studio.test.bladelight;

import engine.apps.studio.scenery : assemble, SceneryTables;
import engine.apps.studio.screen : hudOf, looksOf;
import engine.apps.studio.sound : soundsOf;
import engine.apps.studio.tables : LookTables, visualsOf;
import engine.apps.studio.test.effects : armed;
import engine.apps.studio.test.online : Pair;
import engine.assets.content : Content;
import engine.assets.cooked : Meshes;
import engine.client.input.controls : Controls;
import engine.client.view.bladelight : stopped;
import engine.client.view.fighter : Side;
import engine.client.view.kits : Kind;
import engine.client.view.presentation : Presentation;
import engine.client.view.stage : Stage;
import engine.client.view.visuals : Visuals;
import engine.game.defs : ClassId;
import engine.game.events;
import engine.game.unit : UnitId;
import engine.scene.frame : Fill;
import std.algorithm : all, any, count, filter, find;
import std.array : front;
import std.conv : text;

private enum curseMelee = ClassId(8);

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

unittest // The whole way, from the server's word to the picture: a strike that is parried, countered, absorbed or meets an immune target shows it once, one that lands or misses never.
{ // An immune one comes as damage after a contact that landed
    static struct Case { Outcome contact; bool hurts; Outcome outcome; int absorbed; bool shows; }
    const content = Content.named("../..", "free");
    const looks = content.load!LookTables;
    const scene = content.load!SceneryTables;
    const body_ = scene.bodies.find!(row => row.class_ == curseMelee).front;
    auto fighter = assemble(new Meshes(content.files), looks.motions, body_, scene.heldItems, (path, mesh, colour) => Fill.init);
    const sides = [Side(fighter, curseMelee), Side(fighter, curseMelee)];
    auto world = new Pair(false, curseMelee, curseMelee, 3, "free").connections[0].view.world;
    foreach (ref row; looks.spellVisuals.filter!(row => row.stopped))
        foreach (one; [Case(Outcome.parry, false, Outcome.hit, 0, true), Case(Outcome.countered, false, Outcome.hit, 0, true),
            Case(Outcome.hit, true, Outcome.immune, 0, true), Case(Outcome.immune, false, Outcome.hit, 0, true), Case(Outcome.hit, true, Outcome.hit, 9000, true),
            Case(Outcome.hit, true, Outcome.hit, 0, false), Case(Outcome.miss, false, Outcome.hit, 0, false), Case(Outcome.dodge, false, Outcome.hit, 0, false)])
        {
            auto view = new Presentation(new Stage(looks.weaponMotions, looks.spellMotions), looksOf(looks), hudOf(looks, content), looks.marks[0].picture,
                soundsOf(looks), null, visualsOf(looks));
            view.begin(world, UnitId(1), sides);
            void hear(GameEvent event, bool predicted) { view.heard(event, predicted); }
            Controls controls;
            view.observe(controls, 0);
            view.press(row.spell, UnitId.init, 1);
            hear(GameEvent(CastLaunched(UnitId(1), row.spell, UnitId(2))), true);
            hear(GameEvent(SpellLanded(UnitId(1), UnitId(2), row.spell, one.contact)), false);
            Damaged hit = {source: UnitId(1), target: UnitId(2), spell: row.spell, outcome: one.outcome, amount: one.absorbed || one.outcome == Outcome.immune ? 0 : 9000, absorbed: one.absorbed};
            if (one.hurts)
                hear(GameEvent(hit), false);
            size_t begun;
            foreach (_; 0 .. 60)
            {
                view.advance(1f / 60);
                begun += view.visuals.active.count!(v => v.fresh && v.row.kit == row.stopped && v.owner == UnitId(2));
            }
            assert(begun == (one.shows ? looks.kitEffects.count!(effect => effect.kit == row.stopped) : 0), text(row.spell, " ", one, " ", begun));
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
