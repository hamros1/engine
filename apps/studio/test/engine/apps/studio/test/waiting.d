/// Dead in a match in which one comes back: what killed them is shown until then, and for the enemy they are the same one afterwards, whatever class they are.
module engine.apps.studio.test.waiting;

import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.yard : Yard;
import engine.core.input : Key;
import engine.core.math : Vec3;
import engine.game.defs;
import engine.game.unit : UnitId;
import engine.game.world : World;
import engine.protocol.holding : ChooseClass;
import engine.protocol.matches : SeekMatch;
import std.conv : text;

unittest // It falls to one blow. After 0.8 s the window says so, 10 s after the blow it is gone, and the enemy still has them as target
{
    foreach (slow; [false, true])
    {
        auto pair = new Pair(slow, ClassId(3), ClassId(4), 32, "free", yard: Yard.held, rounds: true);
        pair.run(40);
        foreach (other; pair.connections)
            other.send(SeekMatch(true, 4, 1));
        pair.run(10 * 60);
        auto one = pair.connections[0], other = pair.connections[1];
        auto world = cast(World) pair.matches.stateOf(one.client.welcome.session);
        assert(world.mode == ModeId(4) && one.playing && other.playing);
        const fallen = one.client.world.area.you, killer = other.client.world.area.you;
        auto recap = pair.windows[0].display.recap;
        const points = pair.windows[0].screen.rounds.point;
        assert(points.there && points.isHidden, text(points));          // from the start on the ledge one sees the wall of shields
        world.unit(world.at(killer)).body_.position = Vec3(0, 0, 0);
        world.unit(world.at(fallen)).body_.position = Vec3(6, 0, 0);
        pair.windows[1].play.actions.controls.facing = 0;
        pair.run(40);
        pair.key(1, Key.tab);
        pair.key(1, Key.tab, false);
        pair.run(30);
        const name = pair.windows[1].screen.target.name;
        assert(pair.windows[1].screen.hasTarget && name == other.client.world.units[fallen].name && !recap.isOpen);
        assert(!pair.windows[0].screen.rounds.point.isHidden);

        foreach (i; 0 .. 60 * 20)                                       // the enemy presses the first two buttons
        {
            if (!world.unit(world.at(fallen)).alive)
                break;
            world.unit(world.at(fallen)).health = 1;
            if (i % 20 == 0)
                foreach (key; [Key.digit1, Key.digit2])
                {
                    pair.key(1, key);
                    pair.key(1, key, false);
                }
            pair.run(1);
        }
        assert(!world.unit(world.at(fallen)).alive);
        pair.run(30);
        assert(!recap.isOpen);
        pair.run(50);
        assert(recap.isOpen && !pair.windows[1].display.recap.isOpen);
        one.send(ChooseClass(4));
        pair.run(8 * 60);
        assert(recap.isOpen && pair.windows[0].screen.rounds.point.returnsIn > 0);
        pair.run(2 * 60);
        assert(world.unit(world.at(fallen)).alive && world.unit(world.at(fallen)).class_ == ClassId(4) && !recap.isOpen);
        assert(other.client.world.units[fallen].definition == 4 && other.view.world.unit(other.view.local(fallen)).class_ == ClassId(4));
        assert(pair.windows[1].screen.hasTarget && pair.windows[1].screen.target.name == name);
    }
}
