/// Two players fight a match, and at home the winner reads what it gave: the real rows, the gate and the windows. PLANS.md, section 70.
module engine.apps.studio.test.levelled;

import engine.apps.studio.test.owning : Closet;
import engine.apps.studio.test.yard : seekBoth;
import engine.client.hud : Spot;
import engine.core.input : Key;
import engine.game.world : World;
import engine.protocol : ExperienceGained, Lessened, LevelRow, More, MoreRow;
import engine.uimodel.views : LevelView;
import std.conv : text;

/// The window of the character is opened and closed with its key. The strip lies where the middle of its box is.
private bool isTold(Closet t)
{
    return t.fight.display.spotAt(800, 200) == Spot(Spot.Kind.gains, 1);
}

unittest // A fight of 30 s: at most 110 for each minute are 55 of the 2,000 for level 2. Nothing is said before the winner is home, and the bar is there at any time
{
    auto t = new Closet;
    auto pair = t.pair;
    auto winner = pair.connections[0], loser = pair.connections[1];
    pair.run(30);
    t.run(1);
    assert(t.fight.screen.level == LevelView("Level 1", "0 of 2,000", 0), text(t.fight.screen.level));
    seekBoth(pair);
    while (!pair.matches.count || !winner.playing || !loser.playing)
        t.run(1);
    auto world = cast(World) pair.matches.stateOf(winner.client.welcome.session);
    const won = world.at(winner.client.world.area.you), lost = world.at(loser.client.world.area.you);
    // both walk to and fro for 25 s and press a button now and then: more than one slice of 20 s
    foreach (i; 0 .. 25)
    {
        foreach (who; 0 .. 2)
        {
            pair.key(who, i % 2 ? Key.s : Key.w);
            pair.key(who, Key.tab);
            foreach (key; [Key.digit1, Key.digit2, Key.digit3, Key.digit4])
                pair.key(who, key);
        }
        world.unit(won).health = world.unit(lost).health = 400_000;     // nobody falls yet
        t.run(60);
        foreach (who; 0 .. 2)
            pair.key(who, i % 2 ? Key.s : Key.w, false);
        assert(!t.fight.screen.advance.title.length);
    }
    while (world.now.number < 1804)         // at 60 steps a second. It ends in one of the next
        t.run(1);
    world.unit(lost).health = 0;
    world.unit(lost).alive = false;
    while (winner.client.world.area.map != 3)
    {
        t.run(1);
        assert(!t.isTold || winner.client.world.area.map == 3);
    }
    t.run(120);
    const said = t.fight.screen.advance;
    assert(said.title == "55 experience" && said.next == "1,945 more to level 2" && said.why == "55 for the win" && !said.reached, text(said));
    assert(t.isTold && said.from == 0 && said.to == 55 / 2000f);
    t.tap(Key.c);
    t.run(5);
    assert(t.fight.screen.level == LevelView("Level 1", "55 of 2,000", 55 / 2000f), text(t.fight.screen.level));
    t.click([800, 200]);
    t.run(60);
    assert(!t.isTold);

    // a new level cannot be sent away before it was said, and waits for a fight to end
    winner.client.levels.gained ~= ExperienceGained(3, true, 400, Lessened.none, [MoreRow(More.rival, 40)], LevelRow(1, 1800, 2000), LevelRow(2, 240, 2000));
    t.run(30);
    assert(t.isTold && t.fight.screen.advance.reached == 2 && t.fight.screen.advance.why == "400 for the win, 40 a rival beaten");
    t.click([800, 200]);
    t.run(120);
    assert(t.isTold);
    t.run(6 * 60);
    assert(!t.isTold);
}
