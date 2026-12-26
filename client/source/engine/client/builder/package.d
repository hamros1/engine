/// Building a world of one's own. While one builds, the view flies, the body stays where it is, and mouse and keys belong to the tool.
module engine.client.builder;

import engine.client.builder.drawing : Drawing, Draws;
import engine.client.builder.flying : Flying;
import engine.client.builder.handles : frame, Mode, View;
import engine.client.builder.picking : Ray, Room;
import engine.client.builder.rising : Rising;
import engine.client.builder.rows;
import engine.client.builder.site : Site, SiteNews;
import engine.client.builder.tool : Tool;
import engine.client.builder.window : BuildWindow;
import engine.core.input : InputEvent, Key, MouseButton;
import engine.core.math : length, Vec2, Vec3, Vec4;
import engine.core.placing : matrixOf, Piece;
import engine.game.builtmap : BuildChange;
import engine.game.collision : CollisionMap;
import engine.scene.effects : Triangles;
import engine.scene.flat : DrawList, FlatVertex;
import engine.scene.frame : AssetId, Camera, Frame, Instance;
import engine.ui.ui : Ui;
import std.algorithm : map, max, min;
import std.array : array;
import std.math : cos, PI, sin;

final class Builder
{
    private Ui ui;
    private const BuildRows rows;
    Site site;
    Tool tool;
    Drawing drawing;
    private Rising rising;
    BuildWindow window;
    private Flying flying;
    private Vec2 size = Vec2(1, 1);
    private Vec2 pointer = Vec2(0, 0);
    private bool control;
    private bool open_, pressedWindow;
    private FlatVertex[] paint;
    private Instance[] all;             /// what the last picture showed
    private AssetId[uint] models;           /// by thing
    private Vec4 delegate(string) colour;
    void delegate(const BuildChange) changed;       /// for whoever walks there

    /// The interface is one of its own: nothing else that lies on the screen is under it. Ground is the map without anything that was built.
    this(Ui ui, const BuildRows rows, Site site, const CollisionMap ground, Vec4 delegate(string) colour, string delegate(const BuildKeyDef) keyName)
    {
        this.ui = ui;
        this.rows = rows;
        this.site = site;
        this.colour = colour;
        changed = (change) {};
        const room = new Room(rows.world);
        tool = new Tool(site, room, rows.world.rules[0], ground);
        drawing = new Drawing(tool, rows, room, ground);
        rising = Rising(rows.strokes[0].eachMs / 1000f, rows.strokes[0].allMs / 1000f);
        window = new BuildWindow(ui, rows, tool, drawing, colour, keyName);
        window.act = (what) { if (what == Act.leave) close(); else act(what); };       // the button says done, and the key puts away first
        window.setMood = (mood) { if (site.owns) site.setMood(mood); };
        foreach (ref look; rows.thingLooks)
            models[look.thing.value] = AssetId.of("thing " ~ look.shape);
    }

    bool isOpen() const { return open_; }
    bool turns() const { return open_ && flying.looks; }
    Camera camera() const { return flying.camera; }

    /// From where the player looks now, but not from behind something that stands between: the view of the player goes through that, and this one shows it.
    void open(Camera from, Vec3 eyes)
    {
        enum float gap = 0.3f, least = 3;       // yards, ours: kept to what stands there, and nearer than this the own body would fill the picture
        if (!site.mayBuild)
            return;
        open_ = true;
        flying = Flying(from);
        float free(Vec3 way, float most) { return max(min(most, tool.meets(Ray(eyes, way)).far - gap), 0); }
        const back = from.position - eyes, far = length(back);
        if (!far || tool.meets(Ray(eyes, back / far)).far >= far)
            return;
        const way = back / far, room = free(way, far), ahead = Vec3(cos(from.yaw), sin(from.yaw), 0);
        flying.camera.position = eyes + (room >= least ? way * room : ahead * free(ahead, 1));      // or from before its face
    }

    /// Also when somebody is called away. Nothing stays chosen, typed or held for the next time.
    void close()
    {
        while (drawing.drop() || tool.drop())
        {
        }
        flying = Flying.init;
        window.rest();
        control = pressedWindow = false;
        open_ = false;
    }

    /// One is typing, so that no key means anything else.
    bool writes() const { return window.writes; }

    /// Everything of keyboard and mouse is the tool's while it is open.
    bool takes(const InputEvent event)
    {
        if (!open_)
            return false;
        const place = Vec2(event.x, event.y);
        final switch (event.kind)
        {
        case InputEvent.Kind.pointer:
            pointer = place;
            return true;
        case InputEvent.Kind.turn:
            flying.turn(event.x, event.y);
            return true;
        case InputEvent.Kind.wheel:
            if (window.covers([pointer.x, pointer.y]))
                window.turn([pointer.x, pointer.y], event.y);
            else if (drawing.holds)
                drawing.turn(event.y, control);
            else
                flying.step(event.y * 1.5f);
            return true;
        case InputEvent.Kind.buttonDown:
            pointer = place;
            down(event);
            return true;
        case InputEvent.Kind.buttonUp:
            pointer = place;
            if (event.button == MouseButton.right)
                flying.looks = false;
            else if (event.button == MouseButton.left)
            {
                if (!pressedWindow)
                {
                    drawing.release();
                    tool.release(view, pointer);
                }
                pressedWindow = false;
            }
            return true;
        case InputEvent.Kind.keyDown, InputEvent.Kind.keyUp, InputEvent.Kind.text:
            if (event.key == Key.leftControl || event.key == Key.rightControl)
                control = event.kind == InputEvent.Kind.keyDown;
            if (!window.takes(event))
                press(event);
            return true;
        case InputEvent.Kind.focusLost:
            control = false;
            pressedWindow = false;
            flying.letGo();
            drawing.stop();
            tool.letGo();
            return false;               // everybody else lets go too
        case InputEvent.Kind.resized, InputEvent.Kind.closed, InputEvent.Kind.pointerLeft:
            return false;
        }
    }

    private void down(const InputEvent event)
    {
        const float[2] at = [pointer.x, pointer.y];
        const covered = window.covers(at);
        if (event.button == MouseButton.left)
        {
            pressedWindow = covered;
            window.click(at);           // elsewhere it ends what is being typed
            if (!covered && (tool.gripped || !drawing.press(view, pointer)))
                tool.press(view, pointer, control);
        }
        else if (event.button == MouseButton.right && !covered)
            flying.looks = true;
    }

    private void press(const InputEvent event)
    {
        const isDown = event.kind == InputEvent.Kind.keyDown;
        if (event.kind == InputEvent.Kind.text)
            return;
        foreach (ref row; rows.keys)
        {
            if (row.key != event.key || row.key == Key.none)
                continue;
            if (row.does <= Act.fast)
            {
                if (!isDown || !control)
                    flying.hold(row.does, isDown);
            }
            else if (isDown && row.control == control)
                act(row.does);
        }
    }

    private void act(Act what)
    {
        final switch (what)
        {
        case Act.forward, Act.back, Act.left, Act.right, Act.up, Act.down, Act.fast:
            break;
        case Act.move: tool.mode = Mode.move; break;
        case Act.turn: tool.mode = Mode.turn; break;
        case Act.size: tool.mode = Mode.size; break;
        case Act.quarter: tool.turn(PI / 2); break;
        case Act.copy: tool.copy(); break;
        case Act.remove: tool.remove(); break;
        case Act.undo: drawing.stop(); tool.letGo(); site.undo(); break;
        case Act.redo: drawing.stop(); tool.letGo(); site.redo(); break;
        case Act.grid: tool.helps.grid = !tool.helps.grid; break;
        case Act.edges: tool.helps.edges = !tool.helps.edges; break;
        case Act.solid: tool.harden(!tool.isSolid); break;
        case Act.window: window.toggle(); break;
        case Act.look:
            const group = tool.chosenPieces;
            if (group.length)
            {
                const box = tool.boxOf(group);
                flying.lookAt(box.middle, length(box.size));
            }
            break;
        case Act.leave:
            if (!drawing.drop() && !tool.drop())
                close();
            break;
        }
    }

    private View view() const { return View(flying.camera, size); }

    /// Once for each picture, also while nobody builds: others may.
    void advance(float seconds, float[2] size)
    {
        this.size = Vec2(size[0] > 0 ? size[0] : 1, size[1] > 0 ? size[1] : 1);
        const news = site.take();
        foreach (ref change; news.changes)
            changed(change);
        if (open_)                              // or it would be said when they build the next time
            foreach (why; news.refused)
                window.refused(why);
        tool.follow(news);
        drawing.follow(news);
        rising.begin(news.rises);
        foreach (both; news.renumbered)
            rising.rename(both[0], both[1]);
        rising.advance(seconds);
        if (!open_)
            return;
        if (!site.mayBuild || news.begun)       // they have come into another world, or may no longer
            return close();
        const rule = &rows.world.rules[0];
        flying.advance(seconds, rule.low, rule.high);
        if (tool.holds && drawing.draws != Draws.place)     // a copy, or a blueprint
            drawing.draws = Draws.place;
        if (drawing.holds)
            drawing.point(view, pointer);
        else
            tool.point(view, pointer);
        drawing.advance(seconds);
        window.show(seconds, [pointer.x, pointer.y], site.pieces.length, rule.pieces);
    }

    /// Everything that stands there, and what hangs on the pointer.
    void show(ref Frame frame, ref Triangles effects)
    {
        const gone = Vec4(0.75f, 0.10f, 0.10f, 0.5f), pale = Vec4(0.95f, 0.90f, 0.86f, 0.5f);     // ours
        all.length = 0;                 // in the memory of the last picture
        all.assumeSafeAppend;
        all ~= frame.instances;
        foreach (ref one; open_ ? tool.pieces : site.pieces)
        {
            all ~= drawn(one.piece);
            all[$ - 1].place = rising.of(one.number, all[$ - 1].place);
            if (drawing.goes(one.number))
                all[$ - 1].shade = gone;
        }
        if (open_)
        {
            foreach (ref piece; tool.ghosts)
                all ~= drawn(piece);
            foreach (ref piece; drawing.pale)
            {
                all ~= drawn(piece);
                all[$ - 1].shade = pale;
            }
            drawing.draw(effects, gone);
        }
        frame.instances = all;
    }

    /// A group as it stands around 0, for a picture of it.
    Instance[] drawn(const Piece[] group) const { return group.map!(piece => drawn(piece)).array; }

    private Instance drawn(const Piece piece) const
    {
        Instance one = {model: models[piece.thing], place: matrixOf(piece.placing), dye: piece.colour / float(rows.world.rules[0].colours), givesWay: true};
        return one;
    }

    /// Lines about what is chosen, the handles, and the windows over them.
    DrawList draw()
    {
        auto list = ui.draw;
        paint.length = 0;
        paint.assumeSafeAppend;
        const now = view;
        const one = ui.unit;
        const gold = colour("title"), white = colour("white");
        if (tool.over && !drawing.holds && drawing.draws != Draws.line)
            foreach (ref piece; site.pieces)
                if (piece.number == tool.over)
                    frame(paint, now, tool.cornersOf(piece.piece), 1.2f * one, Vec4(white.x, white.y, white.z, 0.55f));
        const group = tool.chosenPieces;
        foreach (ref piece; group)
            if (!rising.rises(piece.number))
                frame(paint, now, tool.cornersOf(piece.piece), 1.7f * one, gold);
        foreach (ref ghost; tool.ghosts)
            frame(paint, now, tool.cornersOf(ghost), 1.4f * one, gold);
        if (group.length && site.mayBuild && !drawing.holds && rising.isOver)
        {
            const Vec4[5] colours = [colour("buildX"), colour("buildY"), colour("buildZ"), white, gold];
            tool.handles.draw(paint, now, tool.gripped, colours, one);
        }
        Vec2 from, to;
        if (tool.frame(from, to))
        {
            import engine.client.builder.handles : stroke;

            foreach (line; [[from, Vec2(to.x, from.y)], [Vec2(to.x, from.y), to], [to, Vec2(from.x, to.y)], [Vec2(from.x, to.y), from]])
                stroke(paint, line[0], line[1], 1.5f * one, gold);
        }
        window.draw(paint);
        list.triangles = paint;
        list.lowTriangles = paint.length;
        return list;
    }
}
