/// What the window of the natures says of one's own buttons, on the real rows.
module engine.apps.studio.test.naturepage;

import engine.apps.studio.screen : looksOf;
import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.given : given;
import engine.assets.content : Content;
import engine.client.hexagon : corners, Stand;
import engine.client.naturepage;
import engine.game.defs;
import engine.game.leaning : stands;
import engine.game.unit : UnitId;
import std.algorithm : find, map;
import std.array : array;
import std.conv : text;

private TalentId[] ids(const uint[] numbers...)
{
    return numbers.map!(number => TalentId(number)).array;
}

unittest // Six in the order of the page, and the half of each belongs to that one. All 18 can be chosen, and the vow stays
{
    const rules = given(ClassId(3), null, ClassId(4)).rules;
    const hexagon = hexagonOf(rules);
    assert(hexagon.whole[] == ids(151, 152, 153, 154, 155, 156) && hexagon.half[] == ids(158, 159, 160, 161, 162, 163), text(hexagon));
    foreach (i; 0 .. corners)
        foreach (leaning; [-1, (i + 1) % corners, (i + 5) % corners])
        {
            const all = choosing(rules, hexagon, ids(13, 152, 158, 77), Stand(i, leaning));     // 77 is a technique, which is kept by itself
            assert(all[0] == TalentId(13) && all.length == (leaning < 0 ? 2 : 3) && stands(rules, all) && standOf(hexagon, all) == Stand(i, leaning));
        }
    assert(choosing(rules, hexagon, ids(13, 152, 158), Stand.init) == ids(13));
}

unittest // Heavy on the living weapon in melee: 9,000 and 13,500 with 4% more from Force, 1 s and 1.5 s through 1.03 of Speed, and Impale. Rush says nothing, as nothing of it changes
{
    auto w = given(ClassId(3), null, ClassId(4));
    const looks = looksOf(Content.named("../..", "free").load!LookTables);
    const all = changesBetween(looks, w, w.unit(UnitId(1)), null, ids(151));
    const slash = all.find!(one => one.title == "Slash")[0].all;
    assert(slash.length == 3, text(slash));
    assert(slash[0] == Difference(Difference.Kind.strength, "9,360", "14,040", true), text(slash));
    assert(slash[1] == Difference(Difference.Kind.globalCooldown, "0.97 s", "1.46 s", false), text(slash));
    assert(slash[2] == Difference(Difference.Kind.use, "2 s", "3 s", false), text(slash));
    const impale = all.find!(one => one.title == "Impale")[0].all;
    assert(impale.length == 2 && impale[1] == Difference(Difference.Kind.cooldown, "10 s", "13 s", false), text(impale));
    assert(all.length == 2 && !changesBetween(looks, w, w.unit(UnitId(1)), ids(151), ids(151)).length, text(all));
}

unittest // For all six the window says what one gets and what one pays, against whoever has none, also once it is one's own. On no spec are there more buttons than fit
{
    import engine.game.unit : Body;
    enum most = 9;                          // (500 - 178) / 35, and the healers have as many
    const looks = looksOf(Content.named("../..", "free").load!LookTables);
    foreach (class_; 3 .. 13)
    {
        auto w = given(ClassId(class_), null, ClassId(4)), own = given(ClassId(class_), [SpellId(562)], ClassId(4));
        own.unit(UnitId(1)).talents = ids(151);
        const view = natureOf(looks, hexagonOf(w.rules), w, w.unit(UnitId(1)));
        foreach (i; 0 .. corners)
        {
            foreach (k; 0 .. 2)
                assert(view.gains[i][k].length && view.prices[i][k].length, text(i, k));
            foreach (leaning; [-1, (i + 1) % corners, (i + 5) % corners])
            {
                const all = changesOf(looks, w, w.unit(UnitId(1)), Stand(i, leaning));
                assert(all.length <= most, text(class_, " ", i, leaning, " ", all.length));
                assert(all == changesOf(looks, own, own.unit(UnitId(1)), Stand(i, leaning)), text(class_, " ", i, leaning, all, changesOf(looks, own, own.unit(UnitId(1)), Stand(i, leaning))));
            }
        }
        assert(changesOf(looks, own, own.unit(UnitId(1)), Stand(0)).length && !changesOf(looks, own, own.unit(UnitId(1)), Stand.init).length);
    }
}
