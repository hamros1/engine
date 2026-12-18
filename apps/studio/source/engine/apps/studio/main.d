/// A window onto a map, straight from the developer's own WoW files. Not the game: nothing here moves or fights.
module engine.apps.studio.main;

import engine.apps.studio.png : toPng;
import engine.assets.files : FileSource;
import engine.assets.light : Light;
import engine.assets.model : Model, TextureSlot, TextureUse;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.core.math : Mat4, normalized, Quat, Vec3;
import engine.formats.body_ : Body, Looks, readBody;
import engine.formats.client : clientFiles;
import engine.formats.dbc : Dbc;
import engine.formats.light : lightAt, noon;
import engine.formats.map : readMap, readModel, WholeMap;
import engine.gpu.gpu : Gpu;
import engine.platform.clock : Clock;
import engine.platform.files : localSetting, OpenFile;
import engine.platform.window : Window;
import engine.render.renderer : Renderer;
import engine.scene.frame : AssetId, Camera, Fill, Frame, Instance, Sky;
import std.algorithm : clamp, max;
import std.conv : to;
import std.stdio : stderr, writefln, writeln;

int main(string[] arguments)
{
    if (arguments.length != 6 && arguments.length != 9)
    {
        stderr.writeln("studio ROOT MAP X Y Z                        look around a map from there");
        stderr.writeln("studio ROOT MAP X Y Z YAW PITCH PICTURE.png  save one picture; the angles are in degrees");
        stderr.writeln("Nagrand Arena:       studio . pvpzone05 4055 2921 16");
        return 2;
    }
    const folder = localSetting(arguments[1], "wow");
    if (folder == "")
    {
        stderr.writeln("write the folder of your 3.3.5a client into local/wow.txt");
        return 1;
    }
    const start = Vec3(arguments[3].to!float, arguments[4].to!float, arguments[5].to!float);
    const onlyPicture = arguments.length == 9;

    const clock = Clock.started;
    auto files = clientFiles(name => &new OpenFile(folder ~ "/" ~ name).readAt);
    auto window = new Window("studio: " ~ arguments[2], 1600, 900, onlyPicture ? Window.Shown.no : Window.Shown.yes);
    scope (exit)
        window.close();
    auto gpu = new Gpu(&window.findFunction);
    auto renderer = new Renderer(gpu, 4);

    Instance[] instances = loadMap(renderer, files, arguments[2]);
    instances ~= person(renderer, files, start - Vec3(0, 0, 2.43));
    Frame frame = {camera: Camera(start), sky: skyOf(files), instances: instances};
    writefln("loaded in %.2f seconds", clock.seconds);

    if (onlyPicture)
    {
        frame.camera.yaw = radians(arguments[6].to!float);
        frame.camera.pitch = radians(arguments[7].to!float);
        const target = renderer.draw(frame, window.width, window.height);
        savePicture(arguments[8], gpu.read(target), target.width, target.height);
        writeln(renderer.draws, " draws");
    }
    else
        lookAround(window, gpu, renderer, frame);
    return report(gpu) ? 1 : 0;
}

/// Writes down what the graphics driver complained about, and says whether it did.
private bool report(Gpu gpu)
{
    const complaints = gpu.takeComplaints();
    foreach (complaint; complaints)
        stderr.writeln("OpenGL: ", complaint);
    return complaints.length > 0;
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

/// The same picture can be wanted with and without repeating, so that is part of its name.
private AssetId pictureId(string path, bool repeatU, bool repeatV)
{
    return AssetId.of(path ~ (repeatU ? "|u" : "|") ~ (repeatV ? "v" : ""));
}

private void addModel(Renderer renderer, const ref WholeMap map, string path, const Model model)
{
    AssetId[] pictures;
    foreach (use; model.textures)
    {
        const id = pictureId(use.path, use.repeatU, use.repeatV);
        pictures ~= id;
        if (auto data = use.path in map.textures)
            renderer.add(id, *data, use.repeatU, use.repeatV);
    }
    renderer.add(AssetId.of(path), model, pictures);
}

private Instance[] loadMap(Renderer renderer, FileSource files, string name)
{
    const map = readMap(files, name);
    foreach (path, model; map.models)
        addModel(renderer, map, path, model);
    foreach (tile; map.tiles)
        foreach (path; tile.textures)
            renderer.add(pictureId(path, true, true), map.textures[path], true, true);
    renderer.setGround(map.tiles, path => pictureId(path, true, true));
    Instance[] instances;
    foreach (placement; map.placements)
    {
        Instance instance = {model: AssetId.of(placement.path), place: placement.place};
        instances ~= instance;
    }
    return instances;
}

/// A human standing on that point, to see sizes by.
private Instance person(Renderer renderer, FileSource files, Vec3 feet)
{
    enum path = "character/human/male/humanmale.m2";
    const Looks looks = {race: 1, sex: 0, skin: 0, face: 1, hairStyle: 3, hairColour: 3, beard: 0};
    const body_ = readBody(files, looks);
    WholeMap none;
    addModel(renderer, none, path, readModel(files, path));
    renderer.add(AssetId.of("skin"), body_.skin, false, false);
    renderer.add(AssetId.of("hair"), body_.hair, true, true);
    Instance instance = {model: AssetId.of(path), place: Mat4.transform(feet + Vec3(5, 0, 0), Quat.around(Vec3(0, 0, 1), radians(180)))};
    instance.shapes = body_.shapes;
    instance.fills = [Fill(TextureSlot.body_, AssetId.of("skin")), Fill(TextureSlot.hair, AssetId.of("hair"))];
    return instance;
}

/// Both arenas have no light of their own, so they get the first set of the world's, number 12, at noon.
private Sky skyOf(FileSource files)
{
    const colours = Dbc(files.read("dbfilesclient/lightintband.dbc")), numbers = Dbc(files.read("dbfilesclient/lightfloatband.dbc"));
    const light = lightAt(colours, numbers, 12, noon);
    return Sky(light.towardsSun, light.sun, light.ambient, light.sky, light.fogStart, light.fogEnd);
}

/// W, A, S and D fly, space and X rise and sink, shift is faster, the right mouse button turns, escape ends.
private void lookAround(Window window, Gpu gpu, Renderer renderer, Frame frame)
{
    window.waitForScreen(true);
    const clock = Clock.started;
    double before = 0;
    bool[256] held;
    for (;;)
    {
        foreach (event; window.poll())
            switch (event.kind)
            {
            case InputEvent.Kind.closed:
                return;
            case InputEvent.Kind.keyDown:
                if (event.key == Key.escape)
                    return;
                goto case;
            case InputEvent.Kind.keyUp:
                if (event.key < held.length)
                    held[event.key] = event.kind == InputEvent.Kind.keyDown;
                break;
            case InputEvent.Kind.focusLost:
                held[] = false;
                break;
            case InputEvent.Kind.buttonDown:
            case InputEvent.Kind.buttonUp:
                if (event.button == MouseButton.right)
                    window.captureMouse(event.kind == InputEvent.Kind.buttonDown);
                break;
            case InputEvent.Kind.turn:
                frame.camera.yaw -= event.x * 0.0025f;
                frame.camera.pitch = clamp(frame.camera.pitch - event.y * 0.0025f, -1.55f, 1.55f);
                break;
            default:
                break;
            }
        const now = clock.seconds, passed = cast(float)(now - before);
        before = now;
        float way(Key more, Key less)
        {
            return held[more] - float(held[less]);
        }
        const direction = frame.camera.forward * way(Key.w, Key.s) + frame.camera.right * way(Key.d, Key.a)
            + Vec3(0, 0, way(Key.space, Key.x));
        frame.camera.position += normalized(direction) * (passed * (held[Key.leftShift] ? 40 : 10));

        if (window.width == 0 || window.height == 0)
            continue;
        gpu.show(renderer.draw(frame, window.width, window.height), window.width, window.height);
        window.swap();
        report(gpu);
    }
}
