/// Rounds in Studio's own fight, without a server: the count, the next round, and R for the whole match again.
module engine.apps.studio.test.roundsoffline;

import engine.apps.studio.fight : Fight;
import engine.apps.studio.screen : hudOf, looksOf;
import engine.apps.studio.sound : soundsOf;
import engine.apps.studio.tables : LookTables, spellNamesIn, visualsOf;
import engine.apps.studio.test.practice : drill;
import engine.apps.studio.test.repeated : Bodies;
import engine.apps.studio.test.tooltips : testFonts;
import engine.apps.studio.world : Place;
import engine.assets.content : Content;
import engine.assets.sound : SoundData;
import engine.audio.mixer : Mixer;
import engine.client.speaker : Speaker;
import engine.client.view.stage : Stage;
import engine.core.input : InputEvent, Key;
import engine.core.math : length, Vec3;
import engine.game.defs : ClassId, Tables;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.rounds : isBreak, isPause;
import engine.game.rules : Rules;
import engine.game.unit : Body, UnitId;
import engine.game.world : World;
import std.conv : text;

private enum me = UnitId(1), other = UnitId(2);

unittest
{
    const content = Content.named("../..", "free");
    const rows = content.load!LookTables;
    const rules = new Rules(content.load!Tables);
    Place place = {collision: buildCollision(content.at.load!MapTables)};
    auto sample = new World(rules, place.collision, rules.tables.matchModes[0].id, 1);
    sample.spawn(ClassId(3), 80, 0, Body.init);
    sample.spawn(ClassId(4), 80, 1, Body.init);
    auto hud = hudOf(rows, content);
    hud.resize(1280, 768, testFonts(rows));
    auto speaker = new Speaker(new Mixer, rows.sounds, rows.soundGroups, new SoundData[][](rows.sounds.length));
    auto bodies = Bodies.load();
    auto fight = new Fight(&place, rules, bodies.sides, spellNamesIn(content, rows), Vec3(-5, -3, 0),
        () => new Stage(rows.weaponMotions, rows.spellMotions), looksOf(rows), hud, rows.marks[0].picture,
        soundsOf(rows), speaker, null, visualsOf(rows), 1, [drill(sample, 4).mind]);
    void key(Key which, bool down)
    {
        InputEvent event = {kind: down ? InputEvent.Kind.keyDown : InputEvent.Kind.keyUp, key: which};
        fight.handle(event);
    }
    string[] said;
    void run(size_t frames)
    {
        foreach (_; 0 .. frames)
        {
            fight.advance(1.0 / 60, [1280, 768]);
            if (hud.banner.shown.length && (!said.length || said[$ - 1] != hud.banner.shown))
                said ~= hud.banner.shown;
        }
    }
    World world() => cast(World) fight.play.world;
    void untilFight()
    {
        while (isBreak(world))
            run(1);
        run(3);
    }

    run(1);
    const start = world.unit(me).body_.position;
    assert(isBreak(world) && world.rounds.number == 1 && fight.screen.talents[3].options.length == 3);
    key(Key.w, true);
    run(100);
    assert(world.unit(me).body_.position == start);
    untilFight();
    run(60);
    key(Key.w, false);
    assert(said[$ - 1] == "FIGHT!" && said[$ - 2] == "1", text(said));
    assert(length(world.unit(me).body_.position - start) > 1);

    const match_ = fight.play.world;
    world.unit(other).health = 0;
    world.unit(other).alive = false;
    said = null;
    key(Key.w, true);                           // held from now into the next round
    run(3);
    assert(isPause(world) && !world.unit(other).alive && fight.screen.rounds.mine == 1 && !fight.screen.offer.cards.length);
    assert(said == ["FIGHT!"] || !said.length, text(said));
    run(121);                                   // 2 s, and the step that brings everybody back
    assert(fight.screen.offer.cards.length == 3 && hud.banner.shown == "15");
    assert(fight.play.world is match_ && isBreak(world) && world.rounds.number == 2 && world.rounds.won == [1]);
    assert(world.unit(me).body_.position == start && length(fight.feet(me) - start) < 0.01 && world.unit(other).alive);
    untilFight();
    assert(said[$ - 1] == "FIGHT!" && said[$ - 2] == "1", text(said));
    run(60);
    key(Key.w, false);
    assert(length(world.unit(me).body_.position - start) > 1);

    key(Key.r, true);
    key(Key.r, false);
    run(1);
    assert(fight.play.world !is match_ && isBreak(world) && world.rounds.number == 1 && !world.rounds.won.length);
}
