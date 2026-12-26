/// One of two windows in the village speaks to the keeper of the lanterns with a real click, and the people there find their ways.
/// The gate is at -42, 0 and she stands at -30, 3.2: 12.4 yards. 60 steps at 8.5 yards a second later it is sqrt(3.5^2 + 3.2^2) = 4.7.
module engine.apps.studio.test.talking;

import engine.apps.studio.scenery : assemble, BodyDef, SceneryTables;
import engine.apps.studio.tables : barOf, LookTables;
import engine.apps.studio.test.online : Pair;
import engine.apps.studio.test.tooltips : testFonts;
import engine.apps.studio.test.yard : Yard;
import engine.assets.content : Content;
import engine.assets.cooked : Meshes;
import engine.client.view.fighter : Side;
import engine.client.view.shadows : ShadowBody;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.core.math : length, Vec3, Vec4;
import engine.game.defs : ClassId, Tables;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.people : PersonId, Stroll;
import engine.game.rules : Rules;
import engine.game.step : Command, step;
import engine.game.unit : Body, UnitId;
import engine.game.world : World;
import engine.protocol.messages : UnitKind;
import engine.scene.frame : AssetId, Fill, Frame;
import engine.server.people : PeopleTables;
import std.algorithm : canFind, count, startsWith;
import std.conv : text;

/// Everybody's body, as a window needs them where the people of the village are.
package Side[] everyBody(const Content content, LookTables looks)
{
    const scene = content.load!SceneryTables;
    auto meshes = new Meshes(content.files);
    Side[] bodies;
    foreach (ref row; scene.bodies)
        bodies ~= Side(assemble(meshes, looks.motions, row, scene.heldItems, (path, mesh, colour) => Fill.init), row.class_, barOf(looks, row.class_), row.look, row.stance);
    return bodies;
}

/// And every shadow that can stand behind somebody.
package ShadowBody[] everyShadow(const Content content, const LookTables looks)
{
    auto meshes = new Meshes(content.files);
    ShadowBody[] all;
    foreach (ref row; looks.shadows)
    {
        BodyDef def = {mesh: row.mesh, eyes: row.eyes};
        all ~= ShadowBody(row, assemble(meshes, looks.motions, def, null, (path, mesh, colour) => Fill.init));
    }
    return all;
}

package final class Visit
{
    Pair pair;
    private Side[] bodies;

    this(bool slow, ClassId second = ClassId(4))
    {
        const content = Content.named("../..", "free");
        auto looks = content.load!LookTables;
        bodies = everyBody(content, looks);
        pair = new Pair(slow, ClassId(3), second, 10, "free", bodies, yard: Yard.lived);
        pair.windows[0].display.resize(1600, 900, testFonts(looks));
        run(1);
    }

    Frame run(int steps)
    {
        Frame frame;
        foreach (_; 0 .. steps)
        {
            pair.run(1);
            pair.windows[0].show(frame, null, 16f / 9);
            pair.windows[0].over(frame.camera.projection(16f / 9));
        }
        return frame;
    }

    /// With the right button at the chest of somebody, as of the last picture.
    void click(ushort number, MouseButton button = MouseButton.right)
    {
        const frame = run(1);
        const view = pair.connections[0].view;
        const at = view.world.unit(view.local(number)).body_.position + Vec3(0, 0, 1.2f);
        const seen = frame.camera.projection(16f / 9) * Vec4(at.x, at.y, at.z, 1);
        assert(seen.w > 0);
        foreach (kind; [InputEvent.Kind.buttonDown, InputEvent.Kind.buttonUp])
        {
            InputEvent event = {kind: kind, button: button, x: (seen.x / seen.w + 1) * 800, y: (1 - seen.y / seen.w) * 450};
            pair.windows[0].handle(event);
        }
        run(2);
    }

    void walk(Key key, int steps)
    {
        pair.key(0, key);
        run(steps);
        pair.key(0, key, false);
        run(30);
    }
}

unittest // Too far away nothing is said. Near she speaks, a click brings all her words and the next one closes them. Whoever walks away hears no more
{
    foreach (slow; [false, true])
    {
        auto t = new Visit(slow);
        auto one = t.pair.connections[0];
        t.run(30);
        ushort keeper;
        size_t people;
        foreach (id, ref unit; one.client.world.units)
            if (unit.kind == UnitKind.creature)
            {
                people++;
                if (unit.name == "Akari")
                    keeper = id;
            }
        assert(keeper && people == 5 + 3 && one.view.world.units.length == 10);
        auto window = t.pair.windows[0];
        assert(!window.screen.friends.length);              // nobody is in a team here
        const drawn = t.run(1).instances;
        foreach (mesh; ["akari.mesh", "genta.mesh", "hotaru.mesh", "sayo.mesh", "smith.mesh"])
            assert(drawn.count!(one => one.model == AssetId.of(mesh)) == 1, mesh);      // the server says whose body, and the window has it

        t.click(keeper);
        t.run(40);
        assert(!window.screen.talk.name.length && window.screen.hasTarget && !window.screen.target.hostile);
        t.walk(Key.w, 60);
        t.click(keeper);
        t.run(40);
        assert(window.screen.talk.name == "Akari" && window.screen.talk.text.canFind("light") && window.screen.talk.answers.length == 1 && window.display.talk.isOpen);
        assert(!t.pair.windows[1].screen.talk.name.length);
        // she looks at whoever speaks: from -30, 3.2 to about -33.5, 0
        const looks = one.view.world.unit(one.view.local(keeper)).body_.facing;
        assert(looks > 3.5 && looks < 4.3, text(looks));   // pi and 42 degrees are 3.9

        window.display.talk.press(0);
        t.run(1);
        assert(window.screen.talk.name.length);
        window.display.talk.press(0);
        t.run(2);
        assert(!window.screen.talk.name.length);

        t.click(keeper);
        t.run(40);
        assert(window.screen.talk.name.length);
        t.walk(Key.s, 90);                                  // backwards, 5.5 yards or more
        assert(!window.screen.talk.name.length);
    }
}

unittest // The smith lays the bowl into one's hands once, and after that says what one is at once. The answer about one's nature opens the window for it
{
    auto t = new Visit(true);
    auto one = t.pair.connections[0];
    auto window = t.pair.windows[0];
    t.run(30);
    ushort smith;
    foreach (id, ref unit; one.client.world.units)
        if (unit.name == "Tetsu")
            smith = id;
    assert(smith);
    t.walk(Key.w, 330);                                     // 46.8 yards, to 4.8, 0. Then a quarter to the right
    t.walk(Key.d, 30);
    t.walk(Key.w, 20);
    foreach (ref view; window.screen.names)                 // under his name stands what he does, and under nobody else's
        assert(view.title == (view.name == "Tetsu" ? "Smith" : null), text(view));
    assert(window.screen.names.canFind!(view => view.name == "Tetsu"));
    void says(string begins, string picture, size_t answers)
    {
        t.run(60);
        const talk = &window.screen.talk;
        assert(talk.text.startsWith(begins) && talk.picture == picture && talk.answers.length == answers, text(*talk));
    }
    void answer(size_t which)
    {
        window.display.talk.press(0);                       // all the words at once
        t.run(1);
        window.display.talk.press(which);
        t.run(1);
    }
    t.click(smith);
    says("New hands.", null, 1);
    answer(1);
    says("Around the bowl", "ink-nature-unshaped.rgba", 1);
    answer(1);
    says("Still water", "ink-nature-unshaped.rgba", 3);
    answer(3);
    t.run(30);
    assert(!window.screen.talk.name.length && !window.display.windows.natures.isOpen);
    t.click(smith);
    says("Still water", "ink-nature-unshaped.rgba", 3);
    answer(1);
    t.run(30);
    assert(!window.screen.talk.name.length && window.display.windows.natures.isOpen);
    // Going away closes what he opened, as it ends a talk. What one opens oneself goes along
    t.walk(Key.s, 90);
    assert(!window.display.windows.natures.isOpen);
    window.display.toggleTalents();
    assert(window.display.windows.natures.isOpen);          // the leaf used last
    t.walk(Key.w, 90);
    assert(window.display.windows.natures.isOpen);
    window.display.closeWindows();
    t.click(smith);
    says("Still water", "ink-nature-unshaped.rgba", 3);
    answer(2);
    t.run(30);
    assert(window.display.windows.forge.isOpen);
    t.walk(Key.s, 90);
    assert(!window.display.windows.forge.isOpen);
}

unittest // Every nature has its own water, and nobody but whoever has one sees it
{
    import engine.game.talks : TalkFacts, TalkId;
    import engine.client.naturepage : hexagonOf;

    const content = Content.named("../..", "free");
    auto lives = content.load!PeopleTables;
    const people = lives.on(lives.people[0].map, content.at("tomoshibi").load!MapTables);
    const rows = people[0].talks;
    const tables = content.load!LookTables;
    TalkId bowl;
    foreach (ref row; rows.talks)
        if (row.kept)
            bowl = row.id;
    PersonId smith;
    foreach (ref person; people)
        if (person.def.name == "Tetsu")
            smith = person.def.id;
    const hexagon = hexagonOf(new Rules(content.load!Tables));
    assert(hexagon.there && bowl);
    string[] seen;
    foreach (i; 0 .. 7)
    {
        TalkFacts facts = {heard: [bowl], chosen: i < 6 ? [hexagon.whole[i]] : null};
        const said = rows.greeting(smith, facts);
        foreach (ref row; tables.talkTexts)
            if (row.talk == said.id)
            {
                string own = "ink-nature-unshaped.rgba";
                if (i < 6)
                    foreach (ref talent; tables.talents)
                        foreach (ref look; tables.spellLooks)
                            if (talent.id == hexagon.whole[i] && look.spell == talent.spell)
                                own = look.picture;
                assert(row.picture == own && !seen.canFind(row.text), text(i, row));
                seen ~= row.text;
            }
        assert(rows.answers(said.id, facts).length == 3);
    }
    assert(seen.length == 7);
}

unittest // What the people of the village say to whom: the same words as before there were answers, but each greets first
{
    import engine.game.talks : Mark, MissionDone, MissionId, OptionDoes, TalkFacts, TalkId;

    const content = Content.named("../..", "free");
    auto lives = content.load!PeopleTables;
    const people = lives.on(lives.people[0].map, content.at("tomoshibi").load!MapTables);
    const rows = people[0].talks;
    assert(!rows.problem, rows.problem);
    const texts = content.load!LookTables.talkTexts;
    string words(TalkId id)
    {
        foreach (ref row; texts)
            if (row.talk == id)
                return row.text;
        return null;
    }
    const oil = MissionId(1), book = MissionId(2);
    /// What they say first, and then behind the first answer each time.
    string[] says(string name, TalkFacts facts)
    {
        string[] all;
        foreach (ref person; people)
            if (person.def.name == name)
                for (TalkId id = rows.greeting(person.def.id, facts).id; id; )
                {
                    all ~= words(id);
                    const answers = rows.answers(id, facts);
                    if (answers.length && answers[0].does == OptionDoes.take)
                        facts.taken = [answers[0].mission];
                    id = answers.length ? answers[0].next : TalkId.init;
                }
        return all;
    }
    bool like(string[] said, string[] begins...)
    {
        assert(said.length == begins.length, text(said));
        foreach (i, one; begins)
            assert(said[i].startsWith(one), text(said));
        return true;
    }
    assert(like(says("Akari", TalkFacts(0)), "You found us!", "My lamps are thirsty.", "Thank you."));
    assert(like(says("Akari", TalkFacts(1)), "You are back,", "My lamps are thirsty.", "Thank you."));
    assert(like(says("Akari", TalkFacts(1, [MissionDone(oil, 1)])), "You are back,", "The lantern suits you.", "Thank you."));
    assert(like(says("Akari", TalkFacts(1, [MissionDone(oil, 1)], [oil])), "Thank you."));
    assert(like(says("Genta", TalkFacts(0, null, [oil])), "See how large the moon", "I keep a book,", "The empty shrine,"));
    assert(like(says("Genta", TalkFacts(0, [MissionDone(book, 4)])), "See how large the moon", "I crossed him out,", "The empty shrine,"));
    assert(like(says("Hotaru", TalkFacts(0)), "So many lamps,") && like(says("Sayo", TalkFacts(0)), "I have not seen you") && like(says("Sayo", TalkFacts(2)), "So, did you win?"));
}

unittest // On the real map everybody reaches all their stops, three times round, and is never far from the ground
{
    const content = Content.named("../..", "free");
    const places = content.at("tomoshibi").load!MapTables;
    auto lives = content.load!PeopleTables;
    const rules = new Rules(content.load!Tables);
    foreach (person; lives.on(lives.people[0].map, places))
    {
        auto world = new World(rules, buildCollision(places), typeof(World.mode).init, 1);
        const who = world.spawn(person.def.class_, person.def.level, 0, person.stops[0]);
        auto stroll = Stroll(person.stops, person.def.restMs, person.def.listenMs);
        size_t reached;
        double way = 0;
        foreach (i, stop; person.stops)
            way += length(person.stops[(i + 1) % $].position - stop.position);
        // at 2.5 yards a second, with the rests and a tenth more for the bridge
        const limit = cast(size_t)(3 * 60 * (way / 2.5 * 1.1 + person.stops.length * person.def.restMs / 1000.0)) + 60;
        foreach (_; 0 .. limit)
        {
            step(world, [Command(who, typeof(Command.action)(stroll.next(world, world.unit(who))))]);
            const at = world.unit(who).body_.position;
            assert(at.z > -0.2f, text(person.def.name, " fell at ", at));
            if (length(at - person.stops[reached % $].position) < 0.35f)
                reached++;
            if (person.stops.length == 1 && reached > 3)
                break;
        }
        assert(reached >= 3 * person.stops.length, text(person.def.name, " reached only ", reached, " stops, and stands at ", world.unit(who).body_.position));
    }
}
