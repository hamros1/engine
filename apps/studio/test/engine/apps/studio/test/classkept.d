/// What one chooses as another class in the middle of a match is that one's, and what counts for somebody's luck lives through a death there. On the real rows, over the wire.
module engine.apps.studio.test.classkept;

import engine.apps.studio.test.livingweapon : order;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.rows : even;
import engine.apps.studio.test.yard : sayReady, Yard;
import engine.assets.content : Content;
import engine.core.math : Vec3;
import engine.game.defs;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.rules : Rules;
import engine.game.spiritdefs : Ground;
import engine.game.spirits : Worn, wornFor;
import engine.game.step : ChooseClass, step;
import engine.game.unit;
import engine.game.world : World;
import engine.protocol : ChooseTalent, ChooseWhole, SeekMatch;
import wire = engine.protocol;
import std.algorithm : canFind, map;
import std.array : array;
import std.conv : text;
import std.math : PI;

private enum blade = ClassId(3), hacker = ClassId(7);
private enum standing = 13, open_ = 14, mask = 79, maskSpirit = 106, skin = 121, camouflage = 122;
private enum hold = ModeId(4);

private TalentId[] ids(const uint[] numbers...)
{
    return numbers.map!(number => TalentId(number)).array;
}

/// Both in the break before the first round of a match in which one may become somebody else.
private Pair inMatch(ClassId as, const uint[] before...)
{
    auto pair = new Pair(false, as, as == blade ? hacker : blade, 32, "free", yard: Yard.held, rounds: true);
    pair.run(40);
    if (before.length)
        pair.connections[0].send(ChooseWhole(Ground.matches, before.dup));
    pair.run(5);
    foreach (other; pair.connections)
        other.send(SeekMatch(true, hold.value, 1));
    pair.run(60);
    sayReady(pair);
    pair.run(3 * 60);
    assert(server(pair).mode == hold && pair.connections[0].client.world.area.mode == hold.value, text(server(pair).mode, " ", server(pair).now));
    return pair;
}

private World server(Pair pair) => cast(World) pair.matches.stateOf(pair.connections[0].client.welcome.session);
private const(Worn)[] worn(Pair pair) => pair.characters.of('A').worn;

unittest // As a hacker they choose the blade's skin, which a blade may not borrow. It is the hacker's, and what the blade wears stays. The window is told with the class
{
    auto pair = inMatch(blade, standing, camouflage);
    auto one = pair.connections[0];
    assert(wornFor(worn(pair), blade, Ground.matches) == ids(standing, camouflage) && one.client.whole.matches == [standing, camouflage]);
    one.send(wire.ChooseClass(hacker.value));
    pair.run(5);
    assert(server(pair).unit(server(pair).at(one.client.world.area.you)).class_ == hacker && !one.client.whole.matches.length, text(one.client.whole));
    one.send(ChooseWhole(Ground.matches, [skin]));
    pair.run(5);
    assert(!one.client.whole.failure && one.client.whole.matches == [skin], text(one.client.whole));
    assert(wornFor(worn(pair), blade, Ground.matches) == ids(standing, camouflage) && wornFor(worn(pair), hacker, Ground.matches) == ids(skin), text(worn(pair)));
    // A vow that is sworn by itself joins the choice of the one whom they play
    one.send(ChooseTalent(open_));
    pair.run(5);
    assert(wornFor(worn(pair), blade, Ground.matches) == ids(standing, camouflage) && wornFor(worn(pair), hacker, Ground.matches) == ids(open_, skin), text(worn(pair)));
    one.send(wire.ChooseClass(blade.value));
    pair.run(5);
    assert(one.client.whole.matches == [standing, camouflage], text(one.client.whole));
}

unittest // Cracked Mask is not worn as a spirit beside the technique Half Mask, which does the same, whoever one came as and in whichever order one asks
{
    foreach (spiritFirst; [false, true])
    {
        auto pair = inMatch(hacker);
        auto one = pair.connections[0];
        one.send(wire.ChooseClass(blade.value));
        pair.run(5);
        assert(server(pair).unit(server(pair).at(one.client.world.area.you)).class_ == blade);
        foreach (spirit; [spiritFirst, !spiritFirst])
        {
            if (spirit)
                one.send(ChooseWhole(Ground.matches, [maskSpirit]));
            else
                one.send(ChooseTalent(mask));
            pair.run(5);
        }
        const hasSpirit = wornFor(worn(pair), blade, Ground.matches).canFind(TalentId(maskSpirit)), hasTechnique = pair.characters.of('A').kept.canFind(TalentId(mask));
        assert(hasSpirit == spiritFirst && hasTechnique == !spiritFirst, text(spiritFirst, " ", hasSpirit, " ", hasTechnique));
    }
}

private World held(const TalentId[] kept, ClassId class_ = blade, const(Worn)[] others = null)
{
    const content = Content.named("../..", "free");
    auto w = new World(new Rules(even(content.load!Tables)), buildCollision(content.at.load!MapTables), hold, 1);
    w.spawn(class_, 80, 0, Body(Vec3(-3, -3, 0), 0), null, kept, others);
    w.spawn(blade, 80, 1, Body(Vec3(0, -3, 0), PI));
    return w;
}

unittest // Nor does one bring both into a place, or get both with another class there: the technique is all that is left
{
    assert(held(ids(mask, maskSpirit)).unit(UnitId(1)).talents == ids(mask));
    assert(held(ids(maskSpirit)).unit(UnitId(1)).talents == ids(maskSpirit));
    auto w = held(ids(mask), hacker, [Worn(blade, Ground.matches, ids(maskSpirit))]);
    step(w, [order(UnitId(1), ChooseClass(blade))]);
    assert(w.unit(UnitId(1)).class_ == blade && w.unit(UnitId(1)).talents == ids(mask), text(w.unit(UnitId(1)).talents));
}

unittest // Six times without luck are still six after a death in a match, and begin anew as somebody else
{
    auto w = held(null);
    const unit = &w.unit(UnitId(1));
    w.unit(UnitId(1)).tallies = [Tally(SpellId(375), 6, 7)];
    w.unit(UnitId(1)).alive = false;
    w.restore(UnitId(1), Body(Vec3(-3, -3, 0), 0));
    assert(unit.alive && unit.tallies == [Tally(SpellId(375), 6, 7)]);
    step(w, [order(UnitId(1), ChooseClass(hacker))]);
    assert(unit.class_ == hacker && !unit.tallies.length);
}
