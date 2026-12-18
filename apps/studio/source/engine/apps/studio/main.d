/// A window onto a map, straight from the developer's own WoW files. Not the game: there is nobody to fight.
module engine.apps.studio.main;

import engine.apps.studio.png : toPng;
import engine.apps.studio.walk : Walk;
import engine.apps.studio.world : Fighter, loadFighter, loadPlace, Place, skyOf;
import engine.client.view.animator : closedFingers;
import engine.client.view.bodypose : BodyPose, sample, take, toMatrices;
import engine.client.view.motions : Motion;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.core.math : Mat4, normalized, Vec3;
import engine.core.tabletext : loadTables;
import engine.formats.armour : Point;
import engine.formats.client : clientFiles;
import engine.game.defs : MovementDef;
import engine.gpu.gpu : Gpu;
import engine.platform.clock : Clock;
import engine.platform.files : localSetting, OpenFile, readTextFile;
import engine.platform.window : Window;
import engine.render.renderer : Renderer;
import engine.scene.frame : Camera, Frame, Instance;
import std.algorithm : clamp, max, min;
import std.conv : to;
import std.path : buildPath;
import std.stdio : stderr, writefln, writeln;

private immutable usage = "From the repository:
studio walk MAP X Y Z OUTFIT                 walk around with a human
studio fly MAP X Y Z                         look around without a body
studio picture MAP X Y Z YAW PITCH FILE.png  save one picture; the angles are in degrees
studio motions MAP X Y Z OUTFIT FILE.png     save a picture of every motion, at four moments each
studio motion MAP X Y Z OUTFIT NAME FILE.png save a picture of one motion, at six moments
The outfits are in data/look/outfits.txt; any other word is nobody's, and bare.
Nagrand Arena: studio walk pvpzone05 4055 2921 14 OUTFIT";

int main(string[] arguments)
{
    const command = arguments.length > 1 ? arguments[1] : "";
    const counts = ["walk": 7, "fly": 6, "picture": 9, "motions": 8, "motion": 9];
    if (counts.get(command, 0) != arguments.length)
    {
        stderr.writeln(usage);
        return 2;
    }
    const folder = localSetting(".", "wow");
    if (folder == "")
    {
        stderr.writeln("write the folder of your 3.3.5a client into local/wow.txt");
        return 1;
    }
    const start = Vec3(arguments[3].to!float, arguments[4].to!float, arguments[5].to!float);
    const live = command == "walk" || command == "fly";

    const clock = Clock.started;
    auto files = clientFiles(name => &new OpenFile(folder ~ "/" ~ name).readAt);
    auto window = new Window("studio: " ~ arguments[2], 1600, 900, live ? Window.Shown.yes : Window.Shown.no);
    scope (exit)
        window.close();
    auto gpu = new Gpu(&window.findFunction);
    auto renderer = new Renderer(gpu, 4);
    const place = loadPlace(renderer, files, arguments[2]);
    const fighter = loadFighter(renderer, files, ".", command == "fly" || command == "picture" ? "" : arguments[6]);
    Frame frame = {camera: Camera(start), sky: skyOf(files), instances: place.instances};
    writefln("loaded in %.2f seconds", clock.seconds);

    if (command == "walk")
    {
        const rules = loadTables!Movement(["movement": readTextFile("data/baseline/movement.txt")]).movement[0];
        auto walk = Walk(&place, &fighter, rules, start);
        run(window, gpu, renderer, frame, (event) => walk.handle(event), (seconds) {
            window.captureMouse(walk.controls.wantsMouse);
            walk.advance(seconds);
            walk.show(frame, place.instances, float(window.width) / max(window.height, 1));
        });
    }
    else if (command == "fly")
    {
        Flight flight;
        run(window, gpu, renderer, frame, (event) => flight.handle(event), (seconds) {
            window.captureMouse(flight.turns);
            flight.advance(frame.camera, seconds);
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

private struct Movement
{
    MovementDef[] movement;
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

/// Until escape or the window is closed.
private void run(Window window, Gpu gpu, Renderer renderer, ref Frame frame, scope void delegate(const InputEvent) handle,
    scope void delegate(float seconds) advance)
{
    window.waitForScreen(true);
    const clock = Clock.started;
    double before = 0;
    for (;;)
    {
        foreach (event; window.poll())
        {
            if (event.kind == InputEvent.Kind.closed || event.kind == InputEvent.Kind.keyDown && event.key == Key.escape)
                return;
            handle(event);
        }
        const now = clock.seconds;
        advance(min(cast(float)(now - before), 0.25f));
        before = now;
        if (window.width == 0 || window.height == 0)
            continue;
        gpu.show(renderer.draw(frame, window.width, window.height), window.width, window.height);
        window.swap();
        report(gpu);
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
