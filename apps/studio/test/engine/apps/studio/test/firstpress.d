/// The first press of a spell with a feint casts it, and only a second one in the middle of the cast is a feint. In Studio's own fight, and through the server.
module engine.apps.studio.test.firstpress;

import engine.apps.studio.fight : Fight;
import engine.apps.studio.scenery : assemble, SceneryTables;
import engine.apps.studio.screen : hudOf, looksOf;
import engine.apps.studio.sound : soundsOf;
import engine.apps.studio.tables : barOf, LookTables, spellNamesIn, visualsOf;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.rows : oneFight;
import engine.apps.studio.test.tooltips : testFonts;
import engine.apps.studio.test.vows : bind;
import engine.apps.studio.world : Place;
import engine.assets.content : Content;
import engine.assets.cooked : Meshes;
import engine.assets.sound : SoundData;
import engine.audio.mixer : Mixer;
import engine.client.speaker : Speaker;
import engine.client.view.fighter : Side;
import engine.client.view.stage : Stage;
import engine.core.input : InputEvent, Key;
import engine.core.math : Vec3;
import engine.core.time : fromMs;
import engine.game.cast_ : freeFrom;
import engine.game.defs : ClassId, SpellId, Tables;
import engine.game.habits : feintOf;
import engine.game.launch : trigger;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.rules : Rules;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.scene.frame : Fill;
import std.algorithm : canFind, countUntil;
import std.conv : text;

private enum mind = ClassId(10), melee = ClassId(3);
private enum swap = SpellId(255), grip = SpellId(151), virus = SpellId(117), feint = SpellId(514);

/// Whose button it is, and how long a feint makes one wait for it. All but Swap have one by the spirit Feint alone.
private struct Clap { ClassId class_; SpellId spell; uint feintMs; }
private enum claps = [Clap(mind, swap, 5000), Clap(mind, grip, 2000), Clap(ClassId(12), grip, 2000), Clap(ClassId(5), SpellId(99), 2000), Clap(ClassId(7), SpellId(280), 2000)];

private final class Alone
{
    Place place;
    Fight fight;

    this(ClassId class_)
    {
        const content = Content.named("../..", "free");
        const rows = content.load!LookTables;
        const scene = content.load!SceneryTables;
        auto meshes = new Meshes(content.files);
        auto sides = new Side[2];
        foreach (i, id; [class_, melee])
            foreach (ref row; scene.bodies)
                if (row.class_ == id && !sides[i].fighter)
                    sides[i] = Side(assemble(meshes, rows.motions, row, scene.heldItems, (path, mesh, colour) => Fill.init, null, scene.classMotions), id, barOf(rows, id));
        place.collision = buildCollision(content.at.load!MapTables);
        auto hud = hudOf(rows, content);
        hud.resize(1280, 768, testFonts(rows));
        fight = new Fight(&place, new Rules(oneFight(content.load!Tables)), sides, spellNamesIn(content, rows), Vec3(-5, -3, 0),
            () => new Stage(rows.weaponMotions, rows.spellMotions), looksOf(rows), hud, rows.marks[0].picture, soundsOf(rows),
            new Speaker(new Mixer, rows.sounds, rows.soundGroups, new SoundData[][](rows.sounds.length)), null, visualsOf(rows));
    }

    World world() => cast(World) fight.play.world;

    void run(size_t frames)
    {
        foreach (_; 0 .. frames)
            fight.advance(1.0 / 60, [1280, 768]);
    }
}

private void tap(Fight fight, Key key)
{
    foreach (kind; [InputEvent.Kind.keyDown, InputEvent.Kind.keyUp])
    {
        InputEvent event = {kind: kind, key: key};
        fight.handle(event);
    }
}

private Key keyOf(Fight fight, SpellId spell)
{
    const place = fight.bar[].countUntil!(one => one.spell == spell);
    assert(place >= 0 && place < 12, text(spell.value, " ", place));
    return cast(Key)(Key.digit1 + place);
}

/// Everything that it asks for. Puppet spends a Virus.
private void prepare(World w, UnitId me, UnitId foe, const Clap clap)
{
    if (clap.spell != swap)
        bind(w, me, feint);
    if (clap.class_ == ClassId(7))
        trigger(w, w.unit(me), virus, foe);
}

unittest // Alone: one press begins the cast, one more after 0.3 s makes it a feint, and when that is over the next first press casts again
{
    enum me = UnitId(1), foe = UnitId(2);
    foreach (clap; claps)
    {
        auto alone = new Alone(clap.class_);
        auto w = alone.world;
        alone.run(2);
        prepare(w, me, foe, clap);
        tap(alone.fight, Key.tab);
        alone.run(60);
        assert(feintOf(w.rules, w.unit(me), w.rules.spell(clap.spell)) == clap.feintMs, text(clap));
        foreach (round; 0 .. 2)
        {
            tap(alone.fight, keyOf(alone.fight, clap.spell));
            alone.run(18);
            assert(w.unit(me).cast_.spell == clap.spell && !w.unit(me).cast_.feint, text(clap, round));
            tap(alone.fight, keyOf(alone.fight, clap.spell));
            alone.run(2);
            assert(w.unit(me).cast_.feint, text(clap, round));
            while (w.unit(me).isCasting)
                alone.run(1);
            assert(freeFrom(w, w.unit(me), clap.spell) - w.now == fromMs(clap.feintMs), text(clap, round));
            alone.run(clap.feintMs * 60 / 1000 + 10);
        }
    }
}

unittest // Alone: Swap in the first moment of a Grip is told that something else is being cast. It is neither silent nor a feint, and the Grip goes on
{
    auto alone = new Alone(mind);
    auto w = alone.world;
    string[] told;
    alone.fight.tell = (line) { told ~= line; };
    alone.run(2);
    tap(alone.fight, Key.tab);
    alone.run(60);
    tap(alone.fight, keyOf(alone.fight, grip));
    alone.run(4);
    tap(alone.fight, keyOf(alone.fight, swap));
    alone.run(4);
    assert(told.canFind("psychic_swap: casting") && w.unit(UnitId(1)).cast_.spell == grip && !w.unit(UnitId(1)).cast_.feint, text(told));
}

unittest // Through the server, with and without 100 ms on the line: the first press begins the cast there, and the second makes it a feint
{
    foreach (delay; [false, true])
        foreach (clap; claps)
        {
            auto pair = new Pair(delay, clap.class_, melee, 8, "free", battleSeed: 3);
            auto fight = pair.windows[0];
            const wait = delay ? 30 : 4;
            pair.run(wait);
            auto server = cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);
            const me = server.at(pair.connections[0].client.world.area.you), foe = UnitId(3 - me.value);
            prepare(server, me, foe, clap);
            tap(fight, Key.tab);
            pair.run(60);
            tap(fight, keyOf(fight, clap.spell));
            pair.run(18);
            assert(server.unit(me).cast_.spell == clap.spell && !server.unit(me).cast_.feint, text(clap, delay));
            tap(fight, keyOf(fight, clap.spell));
            pair.run(delay ? 14 : 2);
            assert(server.unit(me).cast_.feint, text(clap, delay));
        }
}
