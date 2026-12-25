/// The colours that tell the classes apart, on the real rows: on every frame, and on the plate of an enemy only.
module engine.apps.studio.test.classcolours;

import engine.apps.studio.screen : hudOf, looksOf;
import engine.apps.studio.tables : barOf, LookTables;
import engine.apps.studio.test.livingweapon : duel;
import engine.assets.content : Content;
import engine.client.models : Models, PlateChoice;
import engine.core.math : Vec3, Vec4;
import engine.game.defs;
import engine.game.mapdata : buildCollision, MapSolidDef, MapTables, SolidKind;
import engine.game.rules : Rules;
import engine.game.step : ChooseClass, Command, step;
import engine.game.unit : Body, UnitId;
import engine.game.world : World;
import engine.uimodel.views : ScreenView;
import std.conv : text;
import std.math : round;

private enum one = UnitId(1), two = UnitId(2), three = UnitId(3);
private enum uint living = 0xFF4F87, machine = 0xF2E52E, curse = 0xA24BFF, psychic = 0x1FD3EE;     // as the user chose them
private enum uint hostile = 0xE03829, friendlyPlate = 0x0000FF, plain = 0x1A9E70;                 // 0.88, 0.22, 0.16 and 0, 0, 1 and 0.10, 0.62, 0.44

private uint bytes(Vec4 colour)
{
    return cast(uint) round(colour.x * 255) << 16 | cast(uint) round(colour.y * 255) << 8 | cast(uint) round(colour.z * 255);
}

/// What the first one sees, with the second as the target, and the plates of friends too.
private ScreenView seen(World w, string set = "free")
{
    const content = Content.named("../..", set);
    const rows = content.load!LookTables;
    auto models = new Models(looksOf(rows), hudOf(rows, content).colourNames, null, w);
    const bar = barOf(rows, w.unit(one).class_);
    return models.view(w, one, two, UnitId.init, bar, PlateChoice(true, true, true));
}

unittest // All ten specs have the colour of their class, on both frames and on an enemy's plate
{
    static immutable uint[13] colours = [3: living, 4: living, 5: machine, 6: living, 7: machine, 8: curse, 9: curse, 10: psychic, 11: curse, 12: psychic];
    foreach (id; 3 .. 13)
    {
        const screen = seen(duel(ClassId(id), 1, ClassId(id)));
        assert(bytes(screen.player.healthColour) == colours[id] && bytes(screen.target.healthColour) == colours[id], text(id));
        assert(screen.plates.length == 1 && screen.plates[0].hostile && bytes(screen.plates[0].healthColour) == colours[id], text(id));
    }
}

unittest // A friend and an enemy of the same class: the frames are the same, and the friend's plate stays blue
{
    auto w = duel(ClassId(3), 1, ClassId(5));
    w.spawn(ClassId(5), 80, 0, Body(Vec3(-3, 0, 0), 0));
    const screen = seen(w);
    assert(screen.friends.length == 1 && bytes(screen.friends[0].healthColour) == machine && bytes(screen.target.healthColour) == machine);
    assert(!screen.friends[0].hostile && screen.target.hostile);
    assert(screen.plates.length == 2);
    foreach (ref plate; screen.plates)
        assert(bytes(plate.healthColour) == (plate.unit == three.value ? friendlyPlate : machine));
}

unittest // Narai and WoW's Mage and Rogue have no colour of their own, and stay as they were
{
    foreach (id; [1, 2, 13])
    {
        const screen = seen(duel(ClassId(3), 1, ClassId(id)));
        assert(bytes(screen.target.healthColour) == plain, text(id));
        foreach (ref plate; screen.plates)
            assert(bytes(plate.healthColour) == hostile, text(id));
    }
}

unittest // Whoever comes back as another class has the colour of that one in the next picture
{
    auto w = duel(ClassId(3), 1, ClassId(10));
    const content = Content.named("../..", "free");
    const rows = content.load!LookTables;
    auto models = new Models(looksOf(rows), hudOf(rows, content).colourNames, null, w);
    const bar = barOf(rows, ClassId(3));
    uint[2] now(World world)
    {
        const screen = models.view(world, one, two, UnitId.init, bar, PlateChoice(true));
        return [bytes(screen.target.healthColour), bytes(screen.plates[0].healthColour)];
    }
    assert(now(w) == [psychic, psychic]);
    assert(now(duel(ClassId(3), 1, ClassId(8))) == [curse, curse]);
    assert(now(w) == [psychic, psychic]);
}

unittest // The same after a real choice in the middle of a match, at one's own start: the enemy's frame and plate, a friend's frame and one's own
{
    const content = Content.named("../..", "free");
    const rows = content.load!LookTables;
    MapTables flat;
    flat.solids = [MapSolidDef(1, SolidKind.box, Vec3(0, 0, -1), Vec3(400, 400, 1))];
    auto w = new World(new Rules(content.load!Tables), buildCollision(flat), ModeId(4), 1);
    w.spawn(ClassId(3), 80, 0, Body(Vec3(-10, 0, 0), 0));
    w.spawn(ClassId(10), 80, 1, Body(Vec3(10, 0, 0), 3));
    w.spawn(ClassId(3), 80, 0, Body(Vec3(-10, 2, 0), 0));
    foreach (_; 0 .. 600)
        step(w, null);
    uint[4] now()
    {
        auto models = new Models(looksOf(rows), hudOf(rows, content).colourNames, null, w);
        const bar = barOf(rows, w.unit(one).class_);
        const screen = models.view(w, one, two, UnitId.init, bar, PlateChoice(true));
        return [bytes(screen.player.healthColour), bytes(screen.target.healthColour), bytes(screen.plates[0].healthColour), bytes(screen.friends[0].healthColour)];
    }
    assert(now == [living, psychic, psychic, living]);
    Command to(UnitId who, uint class_) => Command(who, typeof(Command.action)(ChooseClass(ClassId(class_))));
    step(w, [to(one, 5), to(two, 8), to(three, 12)]);
    step(w, null);
    assert(now == [machine, curse, curse, psychic]);
}

unittest // The buttons that light up keep the colours of glow: bone, and not the pink of the health
{
    const content = Content.named("../..", "free");
    const looks = looksOf(content.load!LookTables);
    foreach (ref row; looks.classes)
        if (row.colour)
            assert(row.glow && row.glow != row.colour, row.title);
}
