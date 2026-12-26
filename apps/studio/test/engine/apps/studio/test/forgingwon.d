/// What is won can be forged with: Learned Shell after True Form with its line, Lantern Paper after The Oil Cart, and a piece for a friend in the other window.
/// The real rows, the gate, two windows and a PostgreSQL of its own, as in taught. Only The Oil Cart is written down as done by hand.
module engine.apps.studio.test.forgingwon;

import core.sync.semaphore : Semaphore;
import engine.apps.studio.tables : LookTables;
import engine.apps.studio.test.talking : everyBody;
import engine.apps.studio.test.taught : born, Evening;
import engine.assets.content : Content;
import engine.client.forge : ForgeWindow;
import engine.client.hud : Spot;
import engine.core.input : InputEvent, Key;
import engine.core.math : Vec3;
import engine.game.talks : MissionId, OptionDoes;
import engine.protocol : PartyAct, PartyWish, Talk, UseItem;
import engine.scene.frame : AssetId;
import engine.server.characters.records : AreaEnd, RunArea;
import engine.store.testing : TestDatabase;
import std.algorithm : canFind, count, filter, map, startsWith;
import std.array : array;
import std.conv : text;

private alias Part = ForgeWindow.Part;

/// The first of the two at the smith's.
private struct Smithy
{
    Evening t;
    ForgeWindow forge;
    size_t own;                     /// whose

    void press(Part part, size_t i = 0)
    {
        if (part == Part.act || part == Part.hammer)
            t.run(25);                                  // a great button that has just changed is quiet for 0.4 seconds
        forge.press(ForgeWindow.numberOf(part, i));
        t.run(1);
    }

    void write(Part part, string line)
    {
        press(part);
        foreach (dchar letter; line)
        {
            InputEvent event = {kind: InputEvent.Kind.text, letter: letter};
            t.pair.windows[own].handle(event);
        }
        t.tap(own, Key.enter);
    }

    /// When he has said all of it, the answer with this number, from 1.
    void answer(size_t which)
    {
        auto talk = &t.pair.windows[0].display.talk();
        t.until({ return t.screen(0).talk.name == "Tetsu"; }, "the smith speaks");
        t.run(3 * 60);                                  // 16 words a second
        talk.press(which);
        t.run(30);
    }

    auto piece(size_t who, string title)
    {
        t.until({ return t.has(who, title) == 1; }, title);
        return t.screen(who).goods.things.filter!((ref const one) => one.title == title).front;
    }
}

unittest // Of paper and of shell for oneself, and of shell for a friend who says yes. The window closes when one goes away
{
    auto made = TestDatabase.made("../..");
    if (!made)
        return;
    scope (exit)
        made.drop();
    auto rest = new Semaphore;
    born(made.address, rest);
    const content = Content.named("../..", "free");
    auto t = new Evening(made.address, content, everyBody(content, content.load!LookTables), rest);
    scope (exit)
        t.close();
    const(uint)[] known(size_t who) { return t.line(who).client.goods.materials; }
    t.line(0).send(PartyWish(PartyAct.invite, "Second"));
    t.run(60);
    t.click(1, Spot.Kind.question, 0);
    enum line = "The smith can forge with Learned Shell for you now";
    foreach (ubyte form; 1 .. 3)
    {
        t.go(form);
        t.fell(false, false);
        foreach (who; 0 .. 2)
            assert(t.screen(who).gains.lines.canFind(line) == (form == 2), text(form, t.screen(who).gains));
    }
    foreach (who; 0 .. 2)
        t.until({ return known(who) == [1, 3]; }, "the shell is known");
    AreaEnd cart = {area: RunArea(t.pair.characters.run, 1_000_000), parts: [AreaEnd.Part('A'), AreaEnd.Part('B')]};
    t.pair.characters.won(cart, MissionId(1));
    foreach (who; 0 .. 2)
        t.until({ return known(who) == [1, 2, 3]; }, "and the paper");
    t.run(60);
    foreach (who; 0 .. 2)                               // said once, and not again for what one knew before
        assert(t.pair.windows[who].display.windows.chat.all.count!(one => one.canFind("Lantern Paper")) == 1, text(t.pair.windows[who].display.windows.chat.all));

    // Their bags are full of the test pieces: each puts five of those on
    foreach (who; 0 .. 2)
        foreach (i, id; t.screen(who).goods.things.filter!((ref const thing) => thing.title.startsWith("Test") && thing.wears).map!((ref const thing) => thing.id).array[0 .. 5])
        {
            t.line(who).send(UseItem(cast(uint) (1000 + i), id));
            t.run(40);
        }

    auto one = t.line(0);
    const smith = one.client.world.units.byKeyValue.filter!(unit => unit.value.name == "Tetsu").front.key;
    const there = one.view.world.unit(one.view.local(smith)).body_.position;
    t.put(there + Vec3(-2, 0, 0));
    auto at = Smithy(t, t.pair.windows[0].display.windows.forge);
    one.send(Talk(smith));
    foreach (_; 0 .. 2)                                 // the bowl, once
        at.answer(1);
    at.answer(2);
    assert(at.forge.isOpen);

    // Coats have the looks 115 to 117, mantles 118 to 120 and masks 121 to 123, each in cloth, paper and shell
    at.press(Part.material, 1);
    at.write(Part.name, "Rain Light");
    at.press(Part.act);
    const paper = at.piece(0, "Rain Light");
    assert(paper.material == "Lantern Paper" && paper.look == 116 && paper.maker == "First", text(paper));
    t.run(30);
    t.tap(0, Key.escape);                               // the first one is struck by hand, or not
    at.press(Part.piece, 0);
    at.press(Part.shape, 1);
    at.press(Part.material, 2);
    at.write(Part.name, "Old Back");
    at.press(Part.act);
    const shell = at.piece(0, "Old Back");
    assert(shell.material == "Learned Shell" && shell.look == 120, text(shell));

    t.run(60);
    at.press(Part.piece, 0);
    at.press(Part.shape, 2);
    at.press(Part.material, 2);
    at.write(Part.name, "Quiet Face");
    at.write(Part.friend, "second");                    // and is called by their name below
    at.press(Part.act);
    t.until({ return t.screen(1).question.words.length > 0; }, "the friend is asked");
    assert(at.forge.does == ForgeWindow.Does.nothing);  // and not asked twice
    assert(t.screen(1).question.words.startsWith("First") && !t.has(1, "Quiet Face"), t.screen(1).question.words);
    t.run(40);
    t.click(1, Spot.Kind.question, 0);
    const face = at.piece(1, "Quiet Face");
    assert(face.maker == "First" && face.material == "Learned Shell" && face.look == 123 && !t.has(0, "Quiet Face"), text(face));
    t.wear(1, "Quiet Face");
    foreach (frame; t.run(60))                          // both see it, and nobody else has one
        assert(frame.instances.count!(drawn => drawn.model == AssetId.of("forged_mask_shell.mesh")) == 1);

    // One has a gift, and one's own first piece is struck by hand all the same. No word of the first about it
    t.pair.windows[1].display.open(OptionDoes.forge);
    t.run(5);
    auto other = Smithy(t, t.pair.windows[1].display.windows.forge, 1);
    other.press(Part.piece, 0);
    other.press(Part.sign, 1);
    other.write(Part.name, "Own Hands");
    other.press(Part.act);
    other.piece(1, "Own Hands");
    t.run(30);
    assert(other.forge.strikes.isOn);
    t.tap(1, Key.escape);

    // A friend's piece may be struck by hand too. Who says no is named beside their name, and is not asked again at once
    at.press(Part.piece, 0);
    at.press(Part.shape, 1);
    at.write(Part.name, "Second Back");
    at.press(Part.hammer);                              // the friend's name stands there still
    t.until({ return t.screen(1).question.words.length > 0; }, "asked again");
    t.run(40);
    assert(!at.forge.strikes.isOn);
    t.click(1, Spot.Kind.question, 0);
    at.piece(1, "Second Back");
    t.run(30);
    assert(at.forge.strikes.isOn);
    t.tap(0, Key.escape);
    at.press(Part.cloth, 4);
    foreach (words; ["Second did not take your piece.", "Wait a moment before you ask Second again."])
    {
        at.press(Part.act);
        t.run(60);
        if (t.screen(1).question.words.length)
            t.click(1, Spot.Kind.question, 1);
        t.run(60);
        assert(at.forge.wrong[1] == words, text(at.forge.wrong));
    }

    assert(at.forge.isOpen);
    t.put(there + Vec3(-20, 0, 0));
    assert(!at.forge.isOpen);
}
