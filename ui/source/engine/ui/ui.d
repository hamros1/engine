/// The tree of widgets: made from rows, changed by whoever owns a screen, arranged and drawn once a frame.
module engine.ui.ui;

import engine.core.math : Vec2, Vec4;
import engine.scene.flat : DrawList, Quad;
import engine.scene.font : Font, Shine;
import engine.scene.frame : AssetId;
import engine.ui.defs;
import engine.ui.layout : Anchor, arrange, Box;
import engine.ui.scale : pixelsInWorld, pixelsPerUnit;
import engine.ui.wrap : wrapText;
import std.algorithm : max, maxElement, min, sort, SwapStrategy;
import std.math : round;

/// Names a widget. One that was removed is never found again.
struct WidgetId
{
    private uint index = uint.max, age;

    bool opCast(T : bool)() const
    {
        return index != uint.max;
    }
}

struct Widget
{
    bool shown = true;
    float alpha = 1;                /// its parts share it
    float scale = 1;                /// times its parent's
    Vec2 size;
    Vec2 offset;                    /// of its first anchor
    AssetId picture;
    Vec4 part;
    Vec4 colour;
    bool adds;
    const(char)[] text;
    float share = 1;                /// of a bar or a sweep, 0 to 1
    Shine shine;                    /// a light that runs over the text

    private const(WidgetDef)* def;
    private uint parent, root;
    private uint[2] to;
    private Strata strata;          /// that of the screen it was made in, if any
    private uint age, level;
    private bool used;
    private Vec4 place;
    private float letters = 1;      /// times the size that its font was made for
}

final class Ui
{
    private const(WidgetDef)[] defs;
    private const(TextStyleDef)[] styles;
    private const(ColourDef)[] colours;
    private const(Font)[] fonts;            /// one for each text style
    private Widget[] widgets;               /// the first is the screen
    private uint[] free;
    private float pixels = 1;

@safe:

    this(const WidgetDef[] defs, const TextStyleDef[] styles, const ColourDef[] colours)
    {
        this.defs = defs;
        this.styles = styles;
        this.colours = colours;
        Widget screen = {used: true};
        widgets = [screen];
    }

    /// Fonts are made for the pixels of the window, so a new size needs new ones.
    void resize(float width, float height, const Font[] fonts, float maxScale = float.infinity)
    in (fonts.length == styles.length)
    {
        this.fonts = fonts;
        pixels = min(maxScale, pixelsPerUnit(height));
        widgets[0].place = Vec4(0, 0, width, height);
    }

    /// The height in pixels that a text style needs now.
    static uint pixelsOf(const TextStyleDef style, float width, float height, float maxScale = float.infinity)
    {
        return cast(uint) max(1, round(style.height * (style.inWorld ? pixelsInWorld(width, height) : min(maxScale, pixelsPerUnit(height)))));
    }

    /// Makes a screen, or one copy of something that is shown several times. Without a parent it lies on the whole window. Level lifts it above others
    /// of its strata.
    WidgetId create(string screen, WidgetId parent = WidgetId.init, uint level = 0)
    {
        uint[const(char)[]] made;
        uint root = uint.max;
        uint[] fresh;
        foreach (i, ref def; defs)
        {
            if (def.screen != screen)
                continue;
            const index = place();
            auto widget = &widgets[index];
            widget.def = &defs[i];
            widget.used = true;
            if (root == uint.max)
            {
                root = index;
                widget.parent = parent ? check(parent) : 0;
            }
            else
                widget.parent = def.parent == "" ? root : find(made, def, def.parent);
            widget.root = root;
            widget.strata = index != root ? widgets[root].strata : parent ? widgets[widget.parent].strata : def.strata;
            widget.shown = !def.hidden;
            widget.alpha = def.alpha;
            widget.size = def.size;
            widget.offset = def.offset;
            if (def.picture != "")
                widget.picture = AssetId.of(def.picture);
            widget.part = def.part;
            widget.colour = def.colour ? colour(def.colour) : def.style ? colour(styles[def.style.value - 1].colour) : Vec4(1, 1, 1, 1);
            widget.adds = def.adds;
            widget.text = def.text;
            widget.level = widgets[widget.parent].level + def.raise + (def.kind == Kind.frame) + (index == root ? level : 0);
            made[def.name] = index;
            fresh ~= index;
        }
        if (root == uint.max)
            throw new Exception("there is no screen called " ~ screen);
        foreach (index; fresh)
        {
            const def = widgets[index].def;
            const above = widgets[index].parent;
            widgets[index].to = [def.to == "" ? above : find(made, *def, def.to), def.to2 == "" ? above : find(made, *def, def.to2)];
        }
        return WidgetId(root, widgets[root].age);
    }

    /// A part by its name in the rows.
    WidgetId part(WidgetId root, string name)
    {
        const index = check(root);
        foreach (i, ref widget; widgets)
            if (widget.used && widget.def && widget.root == index && widget.def.name == name)
                return WidgetId(cast(uint) i, widget.age);
        throw new Exception("there is no part called " ~ name ~ " in " ~ widgets[index].def.screen);
    }

    bool has(WidgetId root, string name) const
    {
        const index = check(root);
        foreach (ref widget; widgets)
            if (widget.used && widget.def && widget.root == index && widget.def.name == name)
                return true;
        return false;
    }

    ref Widget opIndex(WidgetId id) return
    {
        return widgets[check(id)];
    }

    Vec4 colour(ColourId id) const
    {
        return colours[id.value - 1].value;
    }

    /// Removes it with everything in it.
    void remove(WidgetId id)
    {
        void drop(uint index) @safe
        {
            foreach (i; 1 .. widgets.length)
                if (widgets[i].used && widgets[i].parent == index)
                    drop(cast(uint) i);
            const age = widgets[index].age + 1;
            widgets[index] = Widget.init;
            widgets[index].age = age;
            free ~= index;
        }
        drop(check(id));
    }

    /// Where it is in the window, as of the last draw.
    Vec4 placeOf(WidgetId id) const
    {
        return widgets[check(id)].place;
    }

    bool contains(WidgetId id, float[2] pointer) const
    {
        const widget = &widgets[check(id)];
        const p = widget.place;
        return widget.shown && pointer[0] >= p.x && pointer[0] < p.z && pointer[1] >= p.y && pointer[1] < p.w;
    }

    /// The root of the screen that takes a click here: the one on top, as of the last draw.
    WidgetId clickableAt(float[2] pointer) const
    {
        uint best;
        foreach (i; 1 .. cast(uint) widgets.length)
            if (widgets[i].used && widgets[i].def.clickable && isShown(i) && contains(WidgetId(i, widgets[i].age), pointer)
                && (!best || rank(i) >= rank(best)))
                best = i;
        if (!best)
            return WidgetId.init;
        const root = widgets[best].root;
        return WidgetId(root, widgets[root].age);
    }

    private bool isShown(uint index) const
    {
        for (; index; index = widgets[index].parent)
            if (!widgets[index].shown)
                return false;
        return true;
    }

    /// WoW's order: strata, level, layer, and text above pictures. What is left has no order in WoW; here it is that of the rows.
    private uint rank(uint index) const
    {
        const def = widgets[index].def;
        return widgets[index].strata << 24 | widgets[index].level << 8 | def.layer << 4 | (def.kind == Kind.text);
    }

    /// Before the first window has a size there are no letters.
    bool hasLetters() const
    {
        return fonts.length > 0;
    }

    ref const(Font) fontOf(WidgetId id) const return
    {
        return fonts[widgets[check(id)].def.style.value - 1];
    }

    /// Pixels of one unit.
    float unit() const
    {
        return pixels;
    }

    /// Finds every place and gives the picture of all that shows, from back to front. What hangs in the world is the low part, and windows are the top one.
    DrawList draw()
    {
        auto boxes = new Box[widgets.length];
        auto shows = new bool[widgets.length];
        auto alphas = new float[widgets.length];
        auto known = new bool[widgets.length];
        boxes[0].name = "the screen";
        boxes[0].scale = pixels;
        boxes[0].placed = true;
        boxes[0].place = widgets[0].place;
        shows[0] = known[0] = true;
        alphas[0] = 1;

        void visit(uint index) @safe
        {
            if (known[index])
                return;
            known[index] = true;
            const above = widgets[index].parent;
            visit(above);
            const widget = widgets[index], def = widget.def;
            shows[index] = shows[above] && widget.shown;
            alphas[index] = alphas[above] * widget.alpha;
            Box box = {name: def.name, size: widget.size, scale: boxes[above].scale * widget.scale};
            if (def.kind == Kind.text)
            {
                const letters = styles[def.style.value - 1].inWorld ? 1 : box.scale / pixels;     // those in the world are made for their size
                widgets[index].letters = letters;
                const height = fonts[def.style.value - 1].height * letters, width = fonts[def.style.value - 1].widthOf(widget.text) * letters;
                if (box.size.x == 0)
                    box.size.x = width / box.scale;
                if (box.size.y == 0)
                    box.size.y = height / box.scale;
            }
            if (def.fill)
                box.anchors = [Anchor(Point.topLeft, above), Anchor(Point.bottomRight, above)];
            else
                box.anchors = [Anchor(def.point, widget.to[0], def.at, widget.offset), Anchor(def.point2, widget.to[1], def.at2, def.offset2)];
            boxes[index] = box;
        }

        uint[] order;
        foreach (i; 1 .. cast(uint) widgets.length)
        {
            if (!widgets[i].used)
            {
                boxes[i].placed = true;
                continue;
            }
            visit(i);
            if (shows[i] && alphas[i] > 0 && widgets[i].def.kind != Kind.frame)
                order ~= i;
        }
        arrange(boxes);
        foreach (i; 1 .. widgets.length)
            widgets[i].place = boxes[i].place;

        order.sort!((a, b) => rank(a) < rank(b), SwapStrategy.stable);
        Quad[] quads;
        size_t[Strata.max + 1] ends;
        foreach (index; order)
        {
            show(widgets[index], alphas[index], quads);
            ends[widgets[index].strata] = quads.length;
        }
        return DrawList(quads, null, ends[Strata.world], 0, ends[0 .. Strata.high].maxElement, size_t.max, ends[0 .. Strata.dialog].maxElement);
    }

    private void show(const Widget widget, float alpha, ref Quad[] quads) const
    {
        const def = widget.def;
        Vec4 colour = widget.colour;
        colour.w = colour.w * alpha;
        const place = Vec4(round(widget.place.x), round(widget.place.y), round(widget.place.z), round(widget.place.w));
        if (def.kind == Kind.text)
        {
            const font = &fonts[def.style.value - 1];
            const letters = widget.letters, height = font.height * letters;
            void write(const(char)[] line, float top) @safe
            {
                const shadow = styles[def.style.value - 1].shadow;
                const width = font.widthOf(line) * letters;
                const x = def.side == Side.left ? place.x : def.side == Side.right ? place.z - width : (place.x + place.z - width) / 2;
                const at = Vec2(round(x), round(top));
                const first = quads.length;
                if (shadow != Vec2.init)
                    font.write(line, at + Vec2(round(shadow.x * pixels), -round(shadow.y * pixels)),
                        Vec4(0, 0, 0, colour.w), quads);
                Shine shine = widget.shine;
                shine.light.w *= alpha;
                font.write(line, at, colour, quads, shine);
                if (letters != 1)
                    foreach (ref quad; quads[first .. $])
                        quad.place = Vec4(at.x + (quad.place.x - at.x) * letters, at.y + (quad.place.y - at.y) * letters,
                            at.x + (quad.place.z - at.x) * letters, at.y + (quad.place.w - at.y) * letters);
            }
            if (def.wraps)
            {
                float top = place.y;
                const lines = wrapText(*font, widget.text, round((widget.place.z - widget.place.x) / letters));
                const stride = lines.length > 1 ? max(height, (place.w - place.y - height) / (lines.length - 1)) : height;
                foreach (line; lines)
                {
                    write(line, top);
                    top += stride;
                }
            }
            else
                write(widget.text, (place.y + place.w - height) / 2);
            return;
        }
        Quad quad = {place: place, part: widget.part, colour: colour, picture: widget.picture, adds: widget.adds};
        if (def.kind == Kind.bar)
        {
            quad.place.z = place.x + (place.z - place.x) * widget.share;
            quad.part.z = widget.part.x + (widget.part.z - widget.part.x) * widget.share;
        }
        else if (def.kind == Kind.sweep)
        {
            quad.sweep = def.back ? widget.share - 1 : widget.share;
            if (quad.sweep == 0)
                return;
        }
        if (widget.share > 0 && quad.place.z > quad.place.x)
            quads ~= quad;
    }

    private uint place()
    {
        if (free.length)
        {
            const index = free[$ - 1];
            free = free[0 .. $ - 1];
            return index;
        }
        widgets ~= Widget.init;
        return cast(uint) widgets.length - 1;
    }

    private uint check(WidgetId id) const
    {
        if (id.index >= widgets.length || widgets[id.index].age != id.age || !widgets[id.index].used)
            throw new Exception("this widget was removed");
        return id.index;
    }

    private static uint find(const uint[const(char)[]] made, const WidgetDef def, const(char)[] name)
    {
        if (const found = name in made)
            return *found;
        throw new Exception((def.screen ~ "." ~ def.name ~ " names " ~ name ~ ", which is not there").idup);
    }
}

version (unittest)
{
    private Ui sample(const WidgetDef[] defs) @safe
    {
        import engine.scene.font : Letter;

        const colours = [ColourDef(ColourId(1), Vec4(1, 0.5, 0, 1))];
        const styles = [TextStyleDef(TextStyleId(1), "font", 10, Outline.none, Vec2(1, -1), false, ColourId(1))];
        Font font = {picture: AssetId(77), height: 10};
        font.letters['a'] = Letter(Vec4(0, 0, 1, 1), 0, 2, 5, 8, 5);
        auto ui = new Ui(defs, styles, colours);
        ui.resize(1024, 768, [font]);
        return ui;
    }
}

@safe unittest // strata before level before layer, and text above pictures; hidden things and their parts are left out
{
    WidgetDef low = {screen: "low", name: "low", kind: Kind.picture, fill: true, strata: Strata.low, layer: Layer.overlay};
    WidgetDef high = {screen: "high", name: "high", strata: Strata.high, fill: true};
    WidgetDef text = {screen: "high", name: "text", kind: Kind.text, style: TextStyleId(1), point: Point.topLeft, text: "a", layer: Layer.border};
    WidgetDef border = {screen: "high", name: "border", kind: Kind.picture, fill: true, layer: Layer.border, picture: "border"};
    WidgetDef back = {screen: "high", name: "back", kind: Kind.picture, fill: true, picture: "back"};
    auto ui = sample([low, high, text, border, back]);
    const top = ui.create("high");
    ui.create("low");
    auto quads = ui.draw.quads;
    assert(quads.length == 5);          // the text has its shadow
    assert(!quads[0].picture.value && quads[1].picture == AssetId.of("back") && quads[2].picture == AssetId.of("border"));
    assert(quads[3].place == Vec4(1, 3, 6, 11) && quads[3].colour == Vec4(0, 0, 0, 1));
    assert(quads[4].place == Vec4(0, 2, 5, 10) && quads[4].colour == Vec4(1, 0.5, 0, 1));
    ui[top].alpha = 0.5;
    assert(ui.draw.quads[4].colour.w == 0.5);
    ui[top].shown = false;
    assert(ui.draw.quads.length == 1);
}

@safe unittest // Letters shrink with their screen: 5 by 8 pixels and 6 apart, 2 below the top of a line of 10, at half the size.
{
    WidgetDef root = {screen: "s", name: "root", size: Vec2(100, 100), point: Point.topLeft};
    WidgetDef line = {screen: "s", name: "line", kind: Kind.text, point: Point.topLeft, text: "aa", style: TextStyleId(1)};
    auto ui = sample([root, line]);
    const id = ui.create("s");
    ui[id].scale = 0.5;
    const quads = ui.draw.quads;
    assert(quads[2].place == Vec4(0, 1, 2.5, 5) && quads[3].place == Vec4(3, 1, 5.5, 5));
}

@safe unittest // The one on top takes the click, for its whole screen. Not what is hidden, also inside something hidden, nor what takes none.
{
    WidgetDef holder = {screen: "holder", name: "holder", size: Vec2(200, 100), point: Point.topLeft};
    WidgetDef root = {screen: "s", name: "root", size: Vec2(100, 100), point: Point.topLeft};
    WidgetDef part = {screen: "s", name: "part", kind: Kind.picture, size: Vec2(50, 50), point: Point.topLeft, clickable: true};
    WidgetDef cover = {screen: "cover", name: "cover", kind: Kind.picture, strata: Strata.tooltip, size: Vec2(200, 200), point: Point.topLeft};
    auto ui = sample([holder, root, part, cover]);
    const under = ui.create("s"), inside = ui.create("holder"), over = ui.create("s", inside);
    ui.create("cover");
    ui.draw();
    assert(ui.clickableAt([10, 10]) == over && !ui.clickableAt([60, 60]) && !ui.clickableAt([float.nan, 10]));
    ui[inside].shown = false;
    assert(ui.clickableAt([10, 10]) == under);
    ui[under].shown = false;
    assert(!ui.clickableAt([10, 10]));
}

@safe unittest // a bar shows its share, also of its picture, and a copy lies in its parent
{
    WidgetDef holder = {screen: "holder", name: "holder", size: Vec2(200, 100), point: Point.bottomLeft};
    WidgetDef bar = {screen: "bar", name: "bar", kind: Kind.bar, size: Vec2(100, 10), point: Point.topLeft, part: Vec4(0, 0, 0.5, 1)};
    auto ui = sample([holder, bar]);
    const holds = ui.create("holder");
    const first = ui.create("bar", holds);
    ui[first].share = 0.25;
    ui[first].offset = Vec2(10, -20);
    const quads = ui.draw.quads;
    assert(quads.length == 1 && quads[0].place == Vec4(10, 688, 35, 698) && quads[0].part == Vec4(0, 0, 0.125, 1));
    ui[first].share = 0;
    assert(ui.draw.quads.length == 0);
}

@safe unittest // what was removed is not found, and its place is used again
{
    import std.exception : assertThrown, collectExceptionMsg;

    WidgetDef root = {screen: "s", name: "root", fill: true};
    WidgetDef part = {screen: "s", name: "part", kind: Kind.picture, fill: true};
    WidgetDef wrong = {screen: "w", name: "wrong", fill: true, to: "nobody"};
    auto ui = sample([root, part, wrong]);
    const first = ui.create("s");
    const inside = ui.part(first, "part");
    ui.remove(first);
    assertThrown(ui[inside]);
    assert(ui.draw.quads.length == 0);
    const second = ui.create("s");
    assertThrown(ui[first]);
    assert(ui.draw.quads.length == 1 && ui.widgets.length == 3 && ui.part(second, "part"));
    assert(collectExceptionMsg(ui.create("w")) == "w.wrong names nobody, which is not there");
    assert(collectExceptionMsg(ui.create("x")) == "there is no screen called x");
}

@safe unittest // WoW's automatic scale: one to one up to 768 lines, 0.9 of it above 853
{
    assert(pixelsPerUnit(768) == 1 && pixelsPerUnit(800) > 0.9999 && pixelsPerUnit(800) < 1.0001);
    assert(pixelsPerUnit(1080) > 1.2655 && pixelsPerUnit(1080) < 1.2657);
}
