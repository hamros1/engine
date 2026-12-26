/// Inspect maps and models or play a local match.
module engine.apps.studio.main;

import engine.apps.studio.atlas : Atlas;
import engine.apps.studio.hunted : Hunted;
import engine.apps.studio.fight : Fight;
import engine.apps.studio.gamelog : keyNotUsed, own;
import engine.game.mind : Mind;
import engine.game.minds : mindOf;
import engine.apps.studio.entering : entranceOf, findServer;
import engine.apps.studio.evenings : GameEvening;
import engine.client.entrance : Entrance;
import engine.client.goods.character : portraitName;
import engine.client.online : Online;
import engine.client.quiet : isQuiet;
import engine.apps.studio.png : toPng;
import engine.apps.studio.portrait : portrait;
import engine.apps.studio.poses : allMotions, oneMotion;
import engine.apps.studio.porch : EntranceViewDef, Porch;
import engine.apps.studio.screen : barsOf, bindingsOf, FontMaker, forgeThings, hudOf, loadPictures, looksOf, macrosOf;
import engine.apps.studio.scenery : loadBody, loadClothes, loadShadows, SceneryTables;
import engine.apps.studio.sound : soundsOf, speakerOf, toWav;
import engine.apps.studio.tables : visualsOf, barOf, LookTables, spellNamesIn;
import engine.apps.studio.walk : Flight, Walk;
import engine.client.view.fighter : Fighter, Side;
import engine.apps.studio.world : loadFighter, loadPlace, Place, skyOf;
import engine.audio.mixer : Mixer;
import engine.assets.content : Content;
import engine.assets.cooked : Meshes;
import engine.client.view.motions : Motion;
import engine.client.view.shadows : ShadowBody;
import engine.client.view.channel : holdAt;
import engine.client.view.stage : AimMarker, Stage;
import engine.core.input : InputEvent, Key;
import engine.core.math : Vec3;
import engine.formats.client : clientFiles;
import engine.game.defs : ClassId, SpellId, Tables;
import engine.game.mapdata : MapTables;
import engine.game.rules : Rules;
import engine.server.sharedrows : SharedRows;
import engine.gpu.gpu : Gpu;
import engine.platform.audio : AudioDevice, audioRate;
import engine.platform.clock : Clock;
import engine.platform.files : keepSetting, localSetting, OpenFile;
import engine.platform.memory : Collecting;
import engine.platform.window : Window;
import engine.render.renderer : Renderer;
import engine.scene.flat : DrawList;
import engine.scene.frame : AssetId, Camera, Frame;
import engine.ui.ui : Ui;
import std.algorithm : canFind, find, max, min;
import std.conv : text, to;
import std.stdio : stderr, writefln, writeln;

private immutable usage = "From the repository:
studio online [--loss]                       log in, and play on the server of local/address.txt, or on this computer
                                             --loss adds 100 ms each way and 2% simulated loss
studio fight MAP X Y Z OUTFIT OTHER          fight a local partner. O toggles it, R restarts with the numbers read again
studio script MAP X Y Z OUTFIT OTHER FILE.png WHAT...
                                             the same fight without a window, with pictures of it and its sound in FILE.wav. Each WHAT is KEY@SECONDS
                                             to press, KEY-@SECONDS to let go, or picture@SECONDS: w@0 w-@1.2 digit1@1.3 picture@1.5
studio walk MAP X Y Z OUTFIT                 walk around with a human
studio fly MAP X Y Z                         look around without a body
studio picture MAP X Y Z YAW PITCH FILE.png  save one picture; the angles are in degrees
studio motions MAP X Y Z OUTFIT FILE.png     save a picture of every motion, at four moments each
studio motion MAP X Y Z OUTFIT NAME FILE.png save a picture of one motion, at six moments
For a configured area use class names instead of outfits, and + between them for more on a side: OUTFIT+FRIEND. WoW maps use outfits.
OTHER can also be a row of mission_forms: the enemy of that mission in that form.
Nagrand Arena: studio fight pvpzone05 4055 2921 14 OUTFIT OTHER";

int main(string[] arguments)
{
    const command = arguments.length > 1 ? arguments[1] : "";
    const counts = ["fight": 8, "walk": 7, "fly": 6, "picture": 9, "motions": 8, "motion": 9];
    const connected = command == "online";
    const loss = connected && arguments[$ - 1] == "--loss";
    if (connected ? arguments.length > 2 + loss : command == "script" ? arguments.length < 10 : counts.get(command, 0) != arguments.length)
    {
        stderr.writeln(usage);
        return 2;
    }
    string ip;
    if (connected && !findServer(ip))
        return 1;
    // WoW map inspection always uses the first set. Configured arenas use the online assets.
    const arena = connected || ((command == "fight" || command == "script")
        && Content.chosen(".").namesIn("areas").canFind(arguments[2]));
    const content = arena ? Content.chosen(".") : Content.named(".");
    const folder = content.hasFiles ? "" : localSetting(".", "wow");
    if (!content.hasFiles && folder == "")
    {
        stderr.writeln("write the folder of your 3.3.5a client into local/wow.txt");
        return 1;
    }
    const start = connected ? Vec3.init : Vec3(arguments[3].to!float, arguments[4].to!float, arguments[5].to!float);
    const live = connected || command == "fight" || command == "walk" || command == "fly";

    const clock = Clock.started;
    auto files = content.hasFiles ? content.files : clientFiles(name => &new OpenFile(folder ~ "/" ~ name).readAt);
    auto window = new Window("studio: " ~ (connected ? "online" : arguments[2]), 1600, 900, live ? Window.Shown.yes : Window.Shown.no);
    scope (exit)
        window.close();
    auto gpu = new Gpu(&window.findFunction);
    auto renderer = new Renderer(gpu, 4);
    const looks = content.load!LookTables;
    const scene = content.load!SceneryTables;
    auto atlas = arena ? new Atlas(gpu, renderer, files, content, scene.pieces) : null;
    Place place;                            // online the server says where
    if (!connected)
        place = arena ? atlas.fieldOf(arguments[2]) : loadPlace(renderer, files, arguments[2]);
    const fighter = arena ? Fighter.init :
        loadFighter(renderer, files, looks.motions, looks.outfits, command == "fly" || command == "picture" ? "" : arguments[6]);
    Frame frame = {camera: Camera(start), sky: arena ? place.sky : skyOf(files), instances: place.instances};

    if (connected || command == "fight" || command == "script")
    {
        const rules = new Rules(content.load!Tables);
        Side[] sides;
        ShadowBody[] shadows;
        size_t ours = 1;
        Hunted hunted;                  // the enemy of a mission in one of its forms, if OTHER names one
        Mind[] minds;                   // for everybody but the player, in the order of the units
        if (arena)
        {
            // Load before logging in. A spawn or a return from stealth must not block a frame on file reads.
            import std.algorithm : any;

            auto meshes = new Meshes(files);
            foreach (ref row; scene.bodies)
                sides ~= Side(loadBody(renderer, meshes, looks.motions, row, scene.heldItems, looks.bodyChanges, scene.classMotions), row.class_, barOf(looks, row.class_), row.look, row.stance);
            if (sides.length)
                loadClothes(renderer, meshes, looks.clothes, looks.clothesSigns, looks.forgeColours, *sides[0].fighter);
            shadows = loadShadows(renderer, meshes, looks.motions, looks.shadows);
            foreach (ref row; looks.outfits)
            {
                if (sides.any!(side => side.class_ == row.class_))
                    continue;
                auto body_ = new Fighter;
                *body_ = loadFighter(renderer, files, looks.motions, looks.outfits, row.outfit);
                sides ~= Side(body_, row.class_, barOf(looks, row.class_));
            }
            if (!connected)
            {
                import engine.core.random : Random;
                import std.random : unpredictableSeed;

                const classes = content.namesIn("classes");
                Side sideFor(string name)
                {
                    foreach (i, label; classes)
                        if (label == name)
                            foreach (side; sides)
                                if (side.class_ == looks.classes[i].id && !side.look)
                                    return side;
                    throw new Exception("there is no fighter for " ~ name);
                }
                import std.algorithm : map;
                import std.array : array, split;
                const own = arguments[6].split("+"), others = arguments[7].split("+");
                ours = own.length;
                hunted = Hunted.named(content, others[0], own.length, sides, &looks);
                sides = own.map!sideFor.array ~ (hunted ? sides.find!(side => side.class_ == hunted.class_ && !side.look)[0 .. 1] : others.map!sideFor.array);
                foreach (i, ref side; sides[1 .. $])
                    minds ~= mindOf(looks, side.class_, rules, live ? Random(unpredictableSeed!ulong) : Random(7 + i));
            }
        }
        else
        {
            const class_ = classOf(looks, arguments[6]);
            auto opponent = new Fighter;
            *opponent = loadFighter(renderer, files, looks.motions, looks.outfits, arguments[7]);
            sides = [Side(&fighter, class_, barOf(looks, class_)), Side(opponent, classOf(looks, arguments[7]))];
        }
        // The server can introduce any of these bodies. Check all their clips before joining.
        const names = content.namesIn("spell_motions");
        foreach (i, ref row; looks.spellMotions)
            if (row.aimMarker == AimMarker.swing)
                foreach (ref side; sides)
                    foreach (ref clip; side.fighter.motions.entries[row.aim].variations)
                    {
                        uint hit;
                        holdAt(clip, hit, names[i]);
                    }
        loadPictures(renderer, files, looks);
        const lamps = forgeThings(renderer, scene.pieces, looks);
        auto before = connected ? new Ui(looks.widgets, looks.textStyles, looks.colours) : null;
        Entrance entrance;
        auto evening = connected ? new GameEvening(".") : null;
        auto mixer = new Mixer;
        auto speaker = speakerOf(mixer, files, looks);          // the same one always: whoever turned the sound off has it off
        for (double since = 0;; since = clock.seconds)      // once for each time that somebody comes into the world
        {
            auto hud = hudOf(looks, content);
            if (live)
                own("interface_size", &hud.menu.size.load);
            hud.menu.size.keep = (percent) => keepSetting(".", "interface_size", text(percent));
            auto fonts = FontMaker(renderer, files, looks.textStyles);
            fonts.fit(hud, window.width, window.height, before);
            Online online;
            if (connected)
            {
                EntranceViewDef[] views;
                place = atlas.entrance(views);
                frame = Frame.init;
                frame.sky = place.sky;
                if (!entrance)
                    entrance = entranceOf(ip, before, looks, rules, content.numberOf!(MapTables, SharedRows), loss, number => atlas.collisionOf(number));
                auto porch = Porch(views, place.drift, looks.classLooks);
                const loaded = clock.seconds - since;
                run(window, gpu, renderer, frame, (event) { entrance.handle(event); return true; }, (seconds) {
                    window.captureMouse(false);
                    fonts.fit(hud, window.width, window.height, before);
                    entrance.step(seconds);
                    const who = sides.find!(side => side.class_ == entrance.shownClass && !side.look);
                    porch.show(frame, place.instances, place.sky.lamps, entrance.shownClass, who.length ? who[0].fighter : null, entrance.shownColour, seconds);
                }, () => entrance.draw(1.0f / 60), () => entrance.isOver);
                if (!entrance.isOver)
                {
                    entrance.close();
                    return 0;
                }
                online = entrance.online;
                since = clock.seconds - loaded;            // without the time at the login, which is the player's
                writeln("connected", loss ? " (100 ms each way, 2% loss)" : "");
            }
            scope (exit)
                if (online && !hud.menu.logsOut)
                    online.close();
            Fight fight;
            auto workshop = arena && !connected ? atlas.workshopAt(atlas.mapOf(arguments[2])) : null;
            auto builder = workshop ? workshop.alone(hud, () => fight.play.world) : null;
            fight = new Fight(&place, rules, sides, spellNamesIn(content, looks), start,
                () => new Stage(looks.weaponMotions, looks.spellMotions, looks.bodyStrains, looks.hitReactions), looksOf(looks), hud, looks.marks[0].picture,
                soundsOf(looks), speaker, online, visualsOf(looks), shakeScale(), minds, ours, hunted);
            fight.play.presentation.things.lamps = lamps.dup;
            fight.buildsIn(builder);
            fight.tell = (line) => writeln(line);
            fight.play.shadows.bodies = shadows;
            fight.play.signs.rows = looks.signs;
            if (!connected)
                fight.reread = () => new Rules((arena ? Content.chosen(".") : Content.named(".")).load!Tables);
            writefln("loaded in %.2f seconds", clock.seconds - since);
            if (builder)
                workshop.follow(builder, place, frame);     // the light and colours of its mood
            if (command == "script")
            {
                playScript(fight, mixer, arguments[9 .. $], arguments[8], place, window, gpu, renderer, frame);
                return report(gpu) ? 1 : 0;
            }
            hud.menu.mayLogOut = connected;
            own("keys", (text) {
                foreach (line; hud.bindings.load(text))
                    stderr.writeln(keyNotUsed(line));
            });
            hud.menu.store = (text) => keepSetting(".", "keys", text);
            auto bars = barsOf(looks, content);
            own("bars", &bars.load);
            bars.store = (text) => keepSetting(".", "bars", text);
            own("places", &hud.loadPlaces);
            hud.places.store = (text) => keepSetting(".", "places", text);
            auto reminder = hud.windows.reminder;
            reminder.today = () { import std.datetime : Clock, Date; return (cast(Date) Clock.currTime).toISOExtString; };
            own("reminders", &reminder.load);
            reminder.store = (text) => keepSetting(".", "reminders", text);
            own("second_bar", (text) { hud.menu.secondBar = text == "on"; });
            hud.menu.keepSecondBar = (on) => keepSetting(".", "second_bar", on ? "on" : "off");
            auto shows = hud.windows.shows;
            own("shadows", (text) { shows.seesShadows = text != "off"; });
            shows.keep = (on) => keepSetting(".", "shadows", on ? "on" : "off");
            auto macros = macrosOf(looks, content);
            own("macros", &macros.load);
            macros.store = (text) => keepSetting(".", "macros", text);
            fight.useBars(bars, macros);
            auto loudspeakers = loudspeakersFor(mixer);
            scope (exit)
                if (loudspeakers)
                    loudspeakers.close();
            auto memory = Collecting.begun;
            const closed = run(window, gpu, renderer, frame, (event) => fight.handle(event), (seconds) {
                const dark = online && online.arriving;
                window.captureMouse(fight.wantsMouse);
                fonts.fit(hud, window.width, window.height, before);
                fight.advance(seconds, [window.width, window.height]);
                if (online)
                {
                    evening.picture(online.line, online.arriving != 0, seconds);
                    atlas.follow(online, place, frame);
                    if (online.worlds.isThere && !online.arriving && !builder)
                    {
                        workshop = atlas.workshopAt(online.client.world.area.map);
                        builder = workshop.served(hud, online.worlds.site);
                    }
                    fight.play.comesTo(online.worlds.isThere ? builder : null);
                }
                if (fight.play.presentation.builder)
                    workshop.follow(builder, place, frame);
                fight.show(frame, place.instances, float(window.width) / max(window.height, 1));
                drawPortrait(fight, renderer);
                memory.look(dark || isQuiet(fight.play));
            }, () => fight.over(frame.camera.projection(float(window.width) / max(window.height, 1))), online ? () => online.stopped.length > 0 : null);
            if (closed || !online || !online.stopped.length && !hud.menu.logsOut)
                break;
            speaker.hush();
            evening.left(online.stopped.length && !online.client.closed);
            if (online.stopped.length)
                stderr.writeln(online.stopped);
            entrance.comeBack();
        }
    }
    else if (command == "walk")
    {
        auto walk = Walk(&place, &fighter, content.load!Tables.movement[0], start, bindingsOf(content.load!LookTables, content));
        run(window, gpu, renderer, frame, (event) { walk.handle(event); return event.key != Key.escape; }, (seconds) {
            window.captureMouse(walk.controls.wantsMouse);
            walk.advance(cast(float) seconds);
            walk.show(frame, place.instances, float(window.width) / max(window.height, 1));
        });
    }
    else if (command == "fly")
    {
        Flight flight;
        run(window, gpu, renderer, frame, (event) { flight.handle(event); return event.key != Key.escape; }, (seconds) {
            window.captureMouse(flight.turns);
            flight.advance(frame.camera, cast(float) seconds);
        });
    }
    else
    {
        if (command == "picture")
        {
            frame.camera.yaw = radians(arguments[6].to!float);
            frame.camera.pitch = radians(arguments[7].to!float);
        }
        else if (command == "motion")
        {
            frame.camera = Camera(start + Vec3(-6, 0, 1.6f), 0, -0.05f, 1.0f);
            frame.instances = place.instances ~ oneMotion(fighter, arguments[7].to!Motion, start);
        }
        else
        {
            frame.camera = Camera(start + Vec3(-17, 0, 9), 0, -0.30f, 1.5f);
            frame.instances = allMotions(fighter, start);
        }
        const target = renderer.draw(frame, window.width, window.height);
        savePicture(arguments[$ - 1], gpu.read(target), target.width, target.height);
        writeln(renderer.draws, " draws");
    }
    return report(gpu) ? 1 : 0;
}

private float shakeScale()
{
    import std.string : isNumeric;

    const setting = localSetting(".", "shake");
    const percent = !setting.length ? 100 : setting.isNumeric ? setting.to!double : -1;
    if (!(percent >= 0 && percent <= 100))
        throw new Exception("local/shake.txt must be a percentage from 0 to 100");
    return percent / 100.0f;
}

/// Null when there is nothing to play on; the fight goes on in silence.
private AudioDevice loudspeakersFor(Mixer mixer)
{
    try
        return new AudioDevice(&mixer.fill);
    catch (Exception problem)
    {
        stderr.writeln("no sound: ", problem.msg);
        return null;
    }
}

/// The class that the outfit belongs to.
private ClassId classOf(const LookTables looks, string outfit)
{
    foreach (ref row; looks.outfits)
        if (row.outfit == outfit)
            return row.class_;
    throw new Exception("there is no outfit " ~ outfit);
}

private float radians(float degrees)
{
    import std.math : PI;

    return degrees * float(PI) / 180;
}

private void savePicture(string path, const(ubyte)[] pixels, uint width, uint height)
{
    import std.file : write;

    write(path, toPng(pixels, width, height));
}

/// Writes down what the graphics driver complained about, and says whether it did.
private bool report(Gpu gpu)
{
    const complaints = gpu.takeComplaints();
    foreach (complaint; complaints)
        stderr.writeln("OpenGL: ", complaint);
    return complaints.length > 0;
}

/// The body in the window of the character, before the picture that shows it.
private void drawPortrait(Fight fight, Renderer renderer)
{
    Frame small;
    uint width, height;
    if (fight.portrait(small, width, height))
        renderer.portrait(AssetId.of(portraitName), small, width, height);
}

/// Until the window is closed, handle returns false or ends says so. With a server no time is left out, however long a picture takes.
private bool run(Window window, Gpu gpu, Renderer renderer, ref Frame frame, scope bool delegate(const InputEvent) handle,
    scope void delegate(double seconds) advance, scope DrawList delegate() over = null, scope bool delegate() ends = null)
{
    window.waitForScreen(true);
    const clock = Clock.started;
    double before = 0;
    for (;;)
    {
        bool leaves, closed;
        foreach (event; window.poll())
        {
            closed |= event.kind == InputEvent.Kind.closed;
            leaves = leaves || closed || !handle(event);
        }
        if (leaves)
            return closed;
        const now = clock.seconds;
        advance(ends ? now - before : min(now - before, 0.25));
        if (ends && ends())
            return false;
        before = now;
        if (window.width == 0 || window.height == 0)
            continue;
        const target = renderer.draw(frame, window.width, window.height);
        if (over)
            renderer.drawOver(over());
        gpu.show(target, window.width, window.height);
        window.swap();
        report(gpu);
    }
}

/// Plays a fight at 60 pictures a second, pressing keys at their times, and saves the pictures asked for as FILE-1.png and so on, and what was heard as
/// FILE.wav.
private void playScript(Fight fight, Mixer mixer, const string[] script, string path, const ref Place place, Window window, Gpu gpu, Renderer renderer, ref Frame frame)
{
    import std.algorithm : findSplit, sort;
    import std.path : stripExtension;
    import std.string : chomp;

    static struct Line
    {
        double at;
        string what;
    }
    Line[] lines;
    foreach (word; script)
    {
        const parts = word.findSplit("@");
        lines ~= Line(parts[2].to!double, parts[0]);
    }
    lines.sort!((a, b) => a.at < b.at);
    uint pictures;
    ulong frames;
    float[] heard;
    scope (success)
    {
        import std.file : write;

        write(path.stripExtension ~ ".wav", toWav(heard));
    }
    foreach (line; lines)
    {
        for (; frames < line.at * 60; frames++)
        {
            fight.advance(1.0f / 60, [window.width, window.height]);
            float[audioRate / 60 * 2] samples;
            mixer.fill(samples);
            heard ~= samples;
        }
        if (line.what != "picture")
        {
            InputEvent event = {kind: line.what == line.what.chomp("-") ? InputEvent.Kind.keyDown : InputEvent.Kind.keyUp, key: line.what.chomp("-").to!Key};
            fight.handle(event);
            continue;
        }
        fight.show(frame, place.instances, float(window.width) / max(window.height, 1));
        drawPortrait(fight, renderer);
        const target = renderer.draw(frame, window.width, window.height);
        renderer.drawOver(fight.over(frame.camera.projection(float(window.width) / max(window.height, 1))));
        savePicture(path.stripExtension ~ "-" ~ (++pictures).to!string ~ ".png", gpu.read(target), target.width, target.height);
        writefln("picture %s at %.2f: %s", pictures, line.at, fight.state);
    }
}

