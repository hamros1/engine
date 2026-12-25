/// Forging at the smith's, through the real window and a server: the wish, the three strikes, the piece that lies in the bags, made anew, and melted.
module engine.apps.studio.test.forging;

import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.owning : Closet;
import engine.assets.content : Content;
import engine.client.forge : ForgeWindow;
import engine.client.hud : Spot;
import engine.client.sounds : Cue, SoundEvent;
import engine.core.input : Key;
import engine.game.colouring : Colouring;
import engine.game.itemdefs : ItemPlace;
import engine.game.talks : OptionDoes;
import engine.protocol.forge : DesignRow, ForgeOffer;
import engine.protocol.party : Question, QuestionKind;
import engine.uimodel.goods : ThingView;
import std.algorithm : countUntil, filter, find;
import std.array : array, front;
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
    // What it would cut in half makes way for it: the strip about the vows and the chat, but not the line that one writes in
    const vows = t.spot(Spot.Kind.reminder, 0);
    auto chat = t.fight.display.windows.chat;
    t.fight.display.open(OptionDoes.forge);
    t.run(5);
    assert(forge.isOpen && t.fight.display.portrait.place.z > 0);
    assert(t.fight.display.spotAt(vows[0], vows[1]).kind != Spot.Kind.reminder && chat.isAway);
    t.tap(Key.enter);
    assert(chat.writing.isOpen && !chat.isAway);
    t.tap(Key.escape);
    assert(forge.isOpen && chat.isAway);
    // The blow is heard in the step that lands it, so with the first picture of it
    uint clangs;
    const clang = Content.named("../..", "free").load!LookTables.eventSounds.find!(row => row.event == SoundEvent.forge).front.sound;
    t.fight.listen = (const Cue[] cues) {
        foreach (ref cue; cues)
            if (cue.sound == clang)
            {
                clangs++;
                assert(forge.strikes.landed == clangs && forge.strikes.flash == 1);
            }
    };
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
    assert(forge.strikes.isDone && clangs == 3, text(clangs));
    t.run(130);                                         // and one sees the piece for 1.5. The button is quiet for 0.4 more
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
    foreach (_; 0 .. 3)                                 // no, keep it, and then all the same
    {
        press(Part.melt);
        t.run(30);
    }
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
    t.run(2);
    assert(!forge.isOpen && !chat.isAway && t.fight.display.spotAt(vows[0], vows[1]).kind == Spot.Kind.reminder);
}

unittest // With the mouse. Two clicks in one picture ask for one piece. A third, when "Put it on" has just come up in the same place, puts nothing on, and 0.4 seconds later one does
{
    auto t = new Closet;
    auto windows = &t.fight.display.windows;
    auto forge = windows.forge;
    void click()
    {
        t.press(true);
        t.press(false);
    }
    void name(string line)
    {
        forge.press(ForgeWindow.numberOf(Part.name));
        t.type(line);
        t.tap(Key.enter);
    }
    const(ThingView)[] forged() { return t.view.things.filter!(one => one.maker.length).array; }
    t.atSmith();
    t.fight.display.open(OptionDoes.forge);
    t.run(30);
    const act = t.spot(Spot.Kind.forge, ForgeWindow.numberOf(Part.act));
    t.point(act);
    foreach (count, title; ["First One", "Second One"])
    {
        forge.press(ForgeWindow.numberOf(Part.piece));
        name(title);
        click();
        click();                                        // no picture between the two
        assert(forge.wishes.length == 1);
        foreach (_; 0 .. 60)
            if (forged.length == count)
                t.run(1);
        t.run(2);
        assert(forged.length == count + 1);
        if (!count)                                     // only the first is struck by hand
            t.tap(Key.escape);
        assert(!forge.strikes.isOn && forge.does == ForgeWindow.Does.wear);
        click();
        t.run(9);                                       // 150 ms
        click();
        t.run(20);
        assert(forged.length == count + 1 && forge.does == ForgeWindow.Does.wear);
        t.run(60);                                      // a second between two wishes of three
    }
    click();
    t.run(20);
    assert(forge.does == ForgeWindow.Does.nothing);     // it is worn

    // 24 of the widest letters stand in the field as one line, smaller: nothing of them is beside it
    forge.press(ForgeWindow.numberOf(Part.piece));
    forge.press(ForgeWindow.numberOf(Part.name));
    t.type("WWWWWWWWWWWWWWWWWWWWWWWW");
    t.run(3);
    const inside = t.spot(Spot.Kind.forge, ForgeWindow.numberOf(Part.name));
    bool isField(float x, float y) { return t.fight.display.spotAt(x, y) == Spot(Spot.Kind.forge, ForgeWindow.numberOf(Part.name)); }
    float[4] field = [inside[0], inside[1], inside[0], inside[1]];
    foreach (i, step; [-1, -1, 1, 1])
        while (i % 2 ? isField(inside[0], field[i] + step) : isField(field[i] + step, inside[1]))
            field[i] += step;
    size_t letters;
    foreach (ref quad; t.drawn.quads)
        if (quad.place.x >= field[0] && quad.place.x < field[2] && quad.place.y >= field[1] && quad.place.w <= field[3] && quad.place.z - quad.place.x < 16 && quad.place.z - quad.place.x > 4)
        {
            letters++;
            assert(quad.place.z <= field[2]);
        }
    assert(letters == 2 * 24, text(letters));           // each with its shadow
}

unittest // A question lies over the window and over the strikes. A click on it answers it and does not strike, and one beside it strikes
{
    auto t = new Closet;
    auto display = t.fight.display;
    auto forge = display.windows.forge;
    t.atSmith();
    display.open(OptionDoes.forge);
    t.run(30);
    void ask(uint number)
    {
        t.pair.connections[0].client.together.ask(Question(number, QuestionKind.party, "Bo", 60));
        t.run(1);
    }
    bool isAsked() { return t.fight.screen.question.words.length > 0; }
    float[2] yes()
    {
        const box = display.asks, unit = (box.z - box.x) / 470;
        return [(box.x + box.z) / 2 - 64 * unit, box.w - 31 * unit];
    }
    ask(900_000_001);
    // Every place of its paper is its own, whatever lies there in the window
    const box = display.asks;
    foreach (i; 1 .. 10)
        foreach (k; 1 .. 10)
            assert(display.spotAt(box.x + (box.z - box.x) * i / 10, box.y + (box.w - box.y) * k / 10).kind == Spot.Kind.question);
    assert(t.drawn.askQuads < t.drawn.quads.length);
    t.click(yes);                                       // 0.18 seconds after it came: it was meant for the window
    assert(isAsked && forge.isOpen);
    t.run(25);
    t.click(yes);
    assert(!isAsked && forge.design.shape == 1);

    // During the strikes
    forge.press(ForgeWindow.numberOf(Part.name));
    t.type("Night Rain");
    t.tap(Key.enter);
    forge.press(ForgeWindow.numberOf(Part.act));
    foreach (_; 0 .. 60)
        if (!forge.strikes.isOn)
            t.run(1);
    assert(forge.strikes.isOn);
    ask(900_000_002);
    t.run(25);
    assert(isAsked && t.drawn.askQuads < t.drawn.quads.length);
    t.click(yes);
    t.run(20);
    assert(!isAsked && forge.strikes.isOn && !forge.strikes.landed);
    t.click(yes);                                       // it is gone, so this is a blow, which takes 0.3 seconds
    t.run(20);
    assert(forge.strikes.isOn && forge.strikes.landed == 1);
}

unittest // The longest names: a giver of 12 letters and a piece of 24. All of the question stands on its paper, at three sizes of the screen
{
    import engine.apps.studio.test.tooltips : testFonts;

    auto t = new Closet;
    const rows = Content.named("../..", "free").load!LookTables;
    foreach (size; [[1600, 900], [1280, 720], [1024, 768]])
    {
        t.fight.display.resize(size[0], size[1], testFonts(rows));
        t.pair.connections[0].client.goods.offer = ForgeOffer(900_000_003, DesignRow(1, 2, 4, 6, 1, "Wwwwwww Wwwwwwww Wwwwwww"));
        t.pair.connections[0].client.together.ask(Question(900_000_003, QuestionKind.forge, "Wwwwwwwwwwww", 60));
        t.run(5);
        assert(t.fight.screen.question.words == "Wwwwwwwwwwww would forge Wwwwwww Wwwwwwww Wwwwwww, Long Coat, Lantern Paper for you.", t.fight.screen.question.words);
        const box = t.fight.display.asks;
        foreach (ref quad; t.drawn.quads[t.drawn.askQuads .. $])
            assert(quad.place.x >= box.x && quad.place.z <= box.z && quad.place.y >= box.y && quad.place.w <= box.w, text(size, quad.place, box));
        t.pair.connections[0].client.together.end(900_000_003);
        t.run(2);
    }
}

unittest // A friend has forged two things for the player, and both are told in one picture: one line in the chat for each, with its own name. Without a piece nothing is said
{
    import engine.protocol.forge : ForgedRow;
    import engine.protocol.items : Belongings;
    import engine.protocol.social : SocialNotice, SocialResult;

    auto t = new Closet;
    auto client = &t.pair.connections[0].client;
    const before = t.fight.display.windows.chat.all.length;
    const notice = SocialNotice(SocialResult.forgedForYou, "Mira");
    client.on(notice);
    t.run(2);
    assert(t.fight.display.windows.chat.all.length == before);
    auto first = ForgedRow(900_000_001, DesignRow(1, 1, 4, 6, 1, "Old Rain"), "Mira", true), second = ForgedRow(900_000_002, DesignRow(1, 1, 4, 6, 1, "Night Rain"), "Mira", true);
    Belongings one = {forged: [first]}, both = {forged: [second, first]};
    client.on(one);
    client.on(notice);
    client.on(both);
    client.on(notice);
    t.run(2);
    const said = t.fight.display.windows.chat.all;
    assert(said[before .. $] == ["Mira forged Old Rain for you. It is in your bags.", "Mira forged Night Rain for you. It is in your bags."], text(said));
}
