/// Forging at the smith's, through the real window and a server: the wish, the three strikes, the piece that lies in the bags, made anew, and melted.
module engine.apps.studio.test.forging;

import engine.apps.studio.test.owning : Closet;
import engine.client.forge : ForgeWindow;
import engine.core.input : Key;
import engine.game.colouring : Colouring;
import engine.game.itemdefs : ItemPlace;
import engine.game.talks : OptionDoes;
import engine.uimodel.goods : ThingView;
import std.algorithm : countUntil, filter;
import std.array : array;
import std.conv : text;
import std.typecons : tuple;

private alias Part = ForgeWindow.Part;

/// From the gate to the smith.
private void atSmith(Closet t)
{
    foreach (way; [tuple(Key.w, 330), tuple(Key.d, 30), tuple(Key.w, 20)])
    {
        t.pair.key(0, way[0]);
        t.run(way[1]);
        t.pair.key(0, way[0], false);
    }
    t.run(10);
}

unittest // The body in the window wears what is chosen. A name of two letters asks for nothing. The first piece is struck by hand, the second is not, and Escape ends the
// strikes. However often one clicks, one piece is made, and it is black until it is put on
{
    auto t = new Closet;
    auto forge = t.fight.display.windows.forge;
    void press(Part part, size_t i = 0)
    {
        forge.press(ForgeWindow.numberOf(part, i));
        t.run(1);
    }
    void answer()
    {
        t.run(40);
    }
    void name(string line)
    {
        press(Part.name);
        foreach (_; 0 .. 24)
            t.type("\b");
        t.type(line);
        t.tap(Key.enter);
    }
    const(ThingView)[] forged()
    {
        return t.view.things.filter!(one => one.maker.length).array;
    }
    t.atSmith();
    t.fight.display.open(OptionDoes.forge);
    t.run(5);
    assert(forge.isOpen && t.fight.display.portrait.place.z > 0);
    press(Part.material, 1);                            // Lantern Paper has to be learned first
    assert(forge.design.material == 1);
    press(Part.cloth, 3);
    press(Part.edge, 5);
    press(Part.sign, 2);
    const shown = t.fight.display.portrait;
    assert(shown.look == t.fight.play.presentation.looks.goods.lookOf(forge.design) && shown.colour == Colouring(4, 6, 2, ItemPlace.body).number && shown.near == 0);
    press(Part.shape, 2);                               // the mask: the picture comes nearer
    t.run(60);
    assert(t.fight.display.portrait.near == 1);
    press(Part.shape, 0);
    name("Ab");
    press(Part.act);
    answer();
    assert(!forged.length && forge.wrong[0] == "3 to 24 letters, single spaces", forge.wrong[0]);
    name("Admins");
    press(Part.act);
    answer();
    assert(!forged.length && forge.wrong[0] == "Somebody or something here is called that already", forge.wrong[0]);
    name("Endrot");
    foreach (_; 0 .. 5)                                 // before the answer has come,
        press(Part.act);
    t.run(1);
    foreach (_; 0 .. 4)                                 // and while it comes. The fifth request in a second would end the session
    {
        press(Part.act);
        t.run(8);
    }
    answer();
    assert(forged.length == 1 && forge.strikes.isOn && forge.does == ForgeWindow.Does.wear);
    with (forged[0])
        assert(title == "Endrot" && maker == "First" && material == "Road Cloth" && look == shown.look && colouring == shown.colour);
    foreach (_; 0 .. 3)                                 // each blow takes 0.3 seconds, 18 steps
    {
        t.press(true);                                  // wherever the pointer is
        t.press(false);
        t.run(30);
    }
    assert(forge.strikes.isDone);
    t.run(100);                                         // and one sees the piece for 1.5
    assert(!forge.strikes.isOn && t.fight.display.portrait.risen == 0 && forged[0].title == "Endrot");
    press(Part.act);                                    // put it on: the colours take one second to rise, 60 steps
    foreach (_; 0 .. 60)
        if (t.fight.display.portrait.risen == 0)
            t.run(1);
    t.run(20);
    assert(t.fight.display.portrait.risen > 0.2f && t.fight.display.portrait.risen < 0.6f, text(t.fight.display.portrait.risen));
    t.run(60);
    assert(t.fight.display.portrait.risen == 1 && forge.does == ForgeWindow.Does.nothing);
    press(Part.act);
    answer();
    assert(forged.length == 1);
    press(Part.piece, 0);
    press(Part.cloth, 3);
    press(Part.edge, 5);
    press(Part.sign, 2);
    name("Second");
    press(Part.act);
    answer();
    assert(forged.length == 2 && !forge.strikes.isOn);
    press(Part.piece, 1 + forged.countUntil!(one => one.title == "Endrot"));     // the first piece again, now blue as the sea. Its shape stays
    press(Part.shape, 1);
    press(Part.cloth, 8);
    press(Part.act);
    answer();
    const now = forged.filter!(one => one.title == "Endrot").front;
    assert(forged.length == 2 && now.look == shown.look && now.colouring == Colouring(9, 6, 2, ItemPlace.body).number);
    press(Part.melt);
    press(Part.melt);                                   // no, keep it
    press(Part.melt);
    press(Part.act);
    answer();
    assert(forged.length == 1 && forged[0].title == "Second");
    press(Part.piece, 0);
    name("Third");
    press(Part.hammer);
    answer();
    assert(forged.length == 2 && forge.strikes.isOn);
    t.tap(Key.escape);
    assert(!forge.strikes.isOn && forge.isOpen);
    t.fight.display.closeWindows();
    assert(!forge.isOpen);
}
