/// Inspect maps and models or play a local match.
module engine.apps.studio.main;

import engine.apps.studio.fight : Fight;
import engine.apps.studio.practice : Practice;
import engine.apps.studio.online : localServer;
import engine.client.online : Online;
import engine.apps.studio.png : toPng;
import engine.apps.studio.screen : barsOf, bindingsOf, FontMaker, hudOf, loadPictures, looksOf, macrosOf;
import engine.apps.studio.scenery : loadBody, placeOf, SceneryTables;
import engine.apps.studio.sound : soundsOf, speakerOf, toWav;
import engine.apps.studio.tables : visualsOf, barOf, knownClass, LookTables, spellNamesIn;
import engine.apps.studio.walk : Walk;
import engine.client.view.fighter : Fighter, Side;
import engine.apps.studio.world : loadFighter, loadPlace, Place, showCollision, skyOf;
import engine.audio.mixer : Mixer;
import engine.assets.content : Content;
import engine.client.view.animator : closedFingers;
import engine.client.view.bodypose : BodyPose, sample, take, toMatrices;
import engine.client.view.motions : Motion;
import engine.client.view.channel : holdAt;
import engine.client.view.stage : AimMarker, Stage;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.core.math : Mat4, normalized, Vec3;
import engine.formats.armour : Point;
import engine.formats.client : clientFiles;
import engine.game.defs : ClassId, SpellId, Tables;
import engine.game.mapdata : buildCollision, MapTables;
import engine.game.rules : Rules;
import engine.gpu.gpu : Gpu;
import engine.platform.audio : AudioDevice, audioRate;
import engine.platform.clock : Clock;
import engine.platform.files : keepSetting, localSetting, OpenFile;
import engine.platform.window : Window;
import engine.render.renderer : Renderer;
import engine.scene.flat : DrawList;
import engine.scene.frame : Camera, Frame, Instance;
import std.algorithm : canFind, clamp, max, min;
import std.conv : to;
import std.stdio : stderr, writefln, writeln;

private immutable usage = "From the repository:
studio online NAME/CLASS [PORT] [--loss]     join the local server (default port 7400)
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
Nagrand Arena: studio fight pvpzone05 4055 2921 14 OUTFIT OTHER";

int main(string[] arguments)
{
    const command = arguments.length > 1 ? arguments[1] : "";
    const counts = ["fight": 8, "walk": 7, "fly": 6, "picture": 9, "motions": 8, "motion": 9];
    const connected = command == "online";
    const loss = connected && arguments[$ - 1] == "--loss";
    const count = arguments.length - loss;
    if (connected ? count < 3 || count > 4 : command == "script" ? arguments.length < 10 : counts.get(command, 0) != arguments.length)
    {
        stderr.writeln(usage);
        return 2;
    }
    // WoW map inspection always uses the first set. Configured arenas use the online assets.
    const arena = connected || ((command == "fight" || command == "script")
        && Content.named(".").namesIn("areas").canFind(arguments[2]));
    const content = arena ? Content.chosen(".") : Content.named(".");
    if (connected && !knownClass(content, arguments[2]))
    {
        stderr.writeln("there is no such class: write NAME/CLASS");
        return 2;
    }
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
    auto window = new Window("studio: " ~ arguments[2], 1600, 900, live ? Window.Shown.yes : Window.Shown.no);
    scope (exit)
        window.close();
    auto gpu = new Gpu(&window.findFunction);
    auto renderer = new Renderer(gpu, 4);
    const looks = content.load!LookTables;
    const scene = content.load!SceneryTables;
    auto collision = arena ? buildCollision(content.load!MapTables) : null;
    const place = scene.scenery.length ? placeOf(renderer, files, collision, scene.scenery) :
        arena ? showCollision(renderer, collision) : loadPlace(renderer, files, arguments[2]);
    const fighter = arena ? Fighter.init :
        loadFighter(renderer, files, looks.motions, looks.outfits, command == "fly" || command == "picture" ? "" : arguments[6]);
    Frame frame = {camera: Camera(start), sky: scene.daylight.length ? scene.daylight[0].sky : skyOf(files), instances: place.instances};

    if (connected || command == "fight" || command == "script")
    {
        const rules = new Rules(content.load!Tables);
        Side[] sides;
        size_t ours = 1;
        Practice[] practice;            // for everybody but the player, in the order of the units
        if (arena)
        {
            // Load before logging in. A spawn or a return from stealth must not block a frame on file reads.
            import std.algorithm : any;

            foreach (ref row; scene.bodies)
                sides ~= Side(loadBody(renderer, files, looks.motions, row, scene.heldItems), row.class_, barOf(looks, row.class_));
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
                                if (side.class_ == looks.classes[i].id)
                                    return side;
                    throw new Exception("there is no fighter for " ~ name);
                }
                import std.algorithm : countUntil, map;
                import std.array : array, split;
                const own = arguments[6].split("+"), others = arguments[7].split("+");
                ours = own.length;
                auto all = sides;
                sides = (own ~ others).map!sideFor.array;
                foreach (i, ref side; sides[1 .. $])
                {
                    const found = looks.practice.countUntil!(row => row.class_ == side.class_);
                    practice ~= found < 0 ? null : new Practice(looks.practice[found], looks.practiceMoves, rules,
                        live ? Random(unpredictableSeed!ulong) : Random(7 + i));
                }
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
        auto hud = hudOf(looks, content);
        auto fonts = FontMaker(renderer, files, looks.textStyles);
        fonts.fit(hud, window.width, window.height, connected);
        auto mixer = new Mixer;
        auto speaker = speakerOf(mixer, files, looks);
        Online online;
        if (connected)
        {
            const port = count == 4 ? arguments[3].to!ushort : ushort(7400);   // apps/server
            try
                online = new Online(localServer(port, loss, arguments[2]), arguments[2], rules, place.collision);
            catch (Exception problem)
            {
                stderr.writeln("cannot join the local server: ", problem.msg);
                return 1;
            }
            writeln("waiting for a match", loss ? " (100 ms each way, 2% loss)" : "");
        }
        scope (exit)
            if (online)
                online.close();
        auto fight = new Fight(&place, rules, sides, spellNamesIn(content, looks), start,
            () => new Stage(looks.weaponMotions, looks.spellMotions, looks.bodyStrains), looksOf(looks), hud, looks.marks[0].picture,
            soundsOf(looks), speaker, online, visualsOf(looks), shakeScale(), practice, ours);
        fight.tell = (line) => writeln(line);
        if (!connected)
            fight.reread = () => new Rules((arena ? Content.chosen(".") : Content.named(".")).load!Tables);
        writefln("loaded in %.2f seconds", clock.seconds);
        if (command == "script")
        {
            playScript(fight, mixer, arguments[9 .. $], arguments[8], place, window, gpu, renderer, frame);
            return report(gpu) ? 1 : 0;
        }
        // The player's own files. One that is damaged costs only itself.
        void own(string name, scope void delegate(string) take)
        {
            try
                take(localSetting(".", name));
            catch (Exception problem)
                stderr.writeln("local/", name, ".txt is not used: ", problem.msg);
        }
        own("keys", (text) {
            foreach (line; hud.bindings.load(text))
                stderr.writeln("local/keys.txt: ", line);
        });
        hud.menu.store = (text) => keepSetting(".", "keys", text);
        auto bars = barsOf(looks, content);
        own("bars", &bars.load);
        bars.store = (text) => keepSetting(".", "bars", text);
        own("places", &hud.loadPlaces);
        hud.places.store = (text) => keepSetting(".", "places", text);
        auto macros = macrosOf(looks, content);
        own("macros", &macros.load);
        macros.store = (text) => keepSetting(".", "macros", text);
        fight.useBars(bars, macros);
        auto loudspeakers = loudspeakersFor(mixer);
        scope (exit)
            if (loudspeakers)
                loudspeakers.close();
        run(window, gpu, renderer, frame, (event) => fight.handle(event), (seconds) {
            window.captureMouse(fight.wantsMouse);
            fonts.fit(hud, window.width, window.height, connected);
            fight.advance(seconds, [window.width, window.height]);
            fight.show(frame, place.instances, float(window.width) / max(window.height, 1));
        }, () => fight.over(frame.camera.projection(float(window.width) / max(window.height, 1))), online);
        if (online && online.stopped.length)
        {
            stderr.writeln(online.stopped);
            return 1;
        }
    }
    else if (command == "walk")
    {
        auto walk = Walk(&place, &fighter, content.load!Tables.movement[0], start,
            bindingsOf(content.load!LookTables, content));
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
    const setting = localSetting(".", "shake");
    const percent = setting.length ? setting.to!uint : 100;
    if (percent > 100)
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

/// Until the window is closed or handle returns false.
private void run(Window window, Gpu gpu, Renderer renderer, ref Frame frame, scope bool delegate(const InputEvent) handle,
    scope void delegate(double seconds) advance, scope DrawList delegate() over = null, Online online = null)
{
    window.waitForScreen(true);
    const clock = Clock.started;
    double before = 0;
    for (;;)
    {
        foreach (event; window.poll())
        {
            if (event.kind == InputEvent.Kind.closed || !handle(event))
                return;
        }
        const now = clock.seconds;
        advance(online ? now - before : min(now - before, 0.25));
        if (online && online.stopped.length)
            return;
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
        const target = renderer.draw(frame, window.width, window.height);
        renderer.drawOver(fight.over(frame.camera.projection(float(window.width) / max(window.height, 1))));
        savePicture(path.stripExtension ~ "-" ~ (++pictures).to!string ~ ".png", gpu.read(target), target.width, target.height);
        writefln("picture %s at %.2f: %s", pictures, line.at, fight.state);
    }
}

/// W, A, S and D fly, space and X rise and sink, shift is faster, the right mouse button turns.
private struct Flight
{
    private bool[256] held;
    bool turns;
    private float yaw = 0, pitch = 0;       /// turned since the last frame

    void handle(const InputEvent event)
    {
        switch (event.kind)
        {
        case InputEvent.Kind.keyDown:
        case InputEvent.Kind.keyUp:
            if (event.key < held.length)
                held[event.key] = event.kind == InputEvent.Kind.keyDown;
            break;
        case InputEvent.Kind.focusLost:
            held[] = false;
            turns = false;
            break;
        case InputEvent.Kind.buttonDown:
        case InputEvent.Kind.buttonUp:
            if (event.button == MouseButton.right)
                turns = event.kind == InputEvent.Kind.buttonDown;
            break;
        case InputEvent.Kind.turn:
            yaw -= event.x * 0.0025f;
            pitch -= event.y * 0.0025f;
            break;
        default:
            break;
        }
    }

    void advance(ref Camera camera, float seconds)
    {
        float way(Key more, Key less)
        {
            return held[more] - float(held[less]);
        }
        camera.yaw += yaw;
        camera.pitch = clamp(camera.pitch + pitch, -1.55f, 1.55f);
        yaw = pitch = 0;
        const direction = camera.forward * way(Key.w, Key.s) + camera.right * way(Key.d, Key.a) + Vec3(0, 0, way(Key.space, Key.x));
        camera.position += normalized(direction) * (seconds * (held[Key.leftShift] ? 40 : 10));
    }
}

private Instance[] oneMotion(const ref Fighter fighter, Motion motion, Vec3 centre)
{
    Instance[] instances;
    foreach (i; 0 .. 6)
        instances ~= posed(fighter, motion, i / 6.0f, centre + Vec3(0, 2.5f - i, 0));
    return instances;
}

private Instance[] posed(const ref Fighter fighter, Motion motion, float share, Vec3 feet)
{
    const clip = &fighter.motions.entries[motion].variations[0];
    BodyPose pose;
    sample(*clip, clip.length * share, pose);
    BodyPose grip;
    sample(fighter.motions.entries[Motion.grip].variations[0], 0, grip);
    take(pose, grip, closedFingers(fighter.bones, fighter.holds(Point.rightHand), fighter.holds(Point.leftHand)));
    Mat4[] matrices;
    toMatrices(fighter.bones, pose, 0, 0, matrices);
    return fighter.instances(feet, 2.4f, matrices);
}

/// Each motion at its beginning, a quarter, half and three quarters, from left to right, five motions in a row.
private Instance[] allMotions(const ref Fighter fighter, Vec3 centre)
{
    Instance[] instances;
    foreach (number; 0 .. (Motion.max + 1) * 4)
    {
        const row = number / 20, column = number % 20;
        instances ~= posed(fighter, cast(Motion)(number / 4), number % 4 / 4.0f, centre + Vec3(12 - row * 4.0f, 14 - column * 1.5f, 0));
    }
    return instances;
}
