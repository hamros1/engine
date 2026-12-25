/// The window of the forge: one's own body with everything on it that one chooses, and the pieces that one has. It only gathers wishes, and what came of
/// them the server says. docs/PLANS.md, section 65.
module engine.client.forge;

import engine.client.forge.strikes;
import engine.client.forge.written;
import engine.client.goods : Wish;
import engine.client.goods.character : portraitName;
import engine.client.goods.rows : GoodsRows;
import engine.client.goodsnews : OwnGoods;
import engine.client.windowink : drawEdge, drawWindow;
import engine.core.input : InputEvent, Key;
import engine.core.math : Vec2, Vec4;
import engine.game.colouring : Colouring;
import engine.game.itemdefs : ItemPlace;
import engine.protocol.forge : DesignRow, Forge, ForgedRow, isPieceName, Melt, OfferForge, Remake;
import engine.protocol.items : ItemResult;
import engine.scene.flat : FlatVertex;
import engine.scene.frame : AssetId;
import engine.ui.ui : Ui, WidgetId;
import std.algorithm : canFind, clamp, countUntil, map;
import std.array : array, replace;
import std.math : PI, sin;
import std.string : strip;

final class ForgeWindow
{
    /// What can be clicked, a hundred numbers for each kind.
    enum Part : ubyte { shape = 1, material, cloth, edge, sign, piece, name, friend, act, hammer, melt, body_ }

    static size_t numberOf(Part part, size_t i = 0)
    {
        return part * 100 + i;
    }

    WidgetId root;
    bool isOpen;
    Wish[] wishes;                          /// until whoever sends them has taken them
    ItemResult fault;                       /// why nothing was asked for, until it has been said. Done: nothing
    DesignRow design;                       /// what is chosen now, without its name
    Strikes strikes;
    private const(GoodsRows)* rows;
    private const(ForgedRow)[] pieces;
    private const(uint)[] known;            /// materials
    private ulong chosen;                   /// the piece that is made anew, or 0
    private uint waits;                     /// the number of the request that is on its way, or 0
    private bool asks, strikesAfter, isMelt;
    private string asked;                   /// the friend, or null
    private string says;
    private WidgetId portrait;
    private WidgetId[][Part.max + 1] cells;
    private Written name, friend;
    private float turn_ = 0, seconds_ = 0, near_ = 0;

    this(Ui ui)
    {
        root = ui.create("forge");
        portrait = ui.part(root, "portrait");
        ui[portrait].picture = AssetId.of(portraitName);
        enum size_t longest = 24;           // letters, as many as the longest name of a piece. That of a character is shorter
        name = Written(ui, ui.part(root, "name"), longest);
        friend = Written(ui, ui.part(root, "friend"), longest);
        foreach (part, words; [Part.act: "act", Part.hammer: "hammer", Part.melt: "melt"])
            cells[part] = [ui.create("option", ui.part(root, words))];
        cells[Part.name] = [name.root];
        cells[Part.friend] = [friend.root];
        cells[Part.body_] = [ui.create("forgeBody", ui.part(root, "body"))];
    }

    void open(Ui ui, bool shown)
    {
        ui[root].shown = isOpen = shown;
        leave();
        strikes.skip();
        asks = false;
        seconds_ = turn_ = near_ = 0;
        if (shown)
            says = null;
    }

    /// Elsewhere was clicked.
    void leave()
    {
        name.writes = friend.writes = false;
    }

    /// What the server said last.
    void tell(const ref OwnGoods goods, const ref GoodsRows rows)
    {
        this.rows = &rows;
        pieces = goods.forged;
        known = goods.materials;
        if (chosen && !pieces.canFind!(one => one.id == chosen))
            choose(0);
        if (!design.shape)
            choose(0);
        if (!design.material && known.length)       // it is told later than what one owns
            design.material = known[0];
    }

    /// This wish has gone out.
    void sent(uint request)
    {
        waits = request;
    }

    void answered(uint request, ItemResult result)
    {
        if (!waits || request != waits)
            return;
        waits = 0;
        if (result != ItemResult.done || !isOpen)
            return;
        says = isMelt ? "gone" : asked ? "asked" : chosen ? "changed" : "done";
        if (strikesAfter)
            strikes.begin();
    }

    // ---- choosing

    /// One of the pieces, or 0 for a new one.
    private void choose(ulong piece)
    {
        says = null;
        const at = pieces.countUntil!(one => one.id == piece);
        chosen = at < 0 ? 0 : piece;
        asks = false;
        if (at >= 0)
        {
            design = DesignRow(pieces[at].design.tupleof[0 .. $ - 1]);
            name.line.set(pieces[at].design.name);
            return;
        }
        name.line.set(null);
        if (!design.shape && rows.forge.shapes.length && rows.forge.colours.length)     // dark, with edges that one sees. Ours
            design = DesignRow(rows.forge.shapes[0].id.value, known.length ? known[0] : 0, rows.forge.colours[0].id.value, rows.forge.colours[$ - 1].id.value);
    }

    void press(size_t number)
    {
        const part = cast(Part) clamp(number / 100, 0, Part.max), i = number % 100;
        if (strikes.isOn)
            return strikes.hit();
        const sure = asks && part == Part.act;
        asks = part == Part.melt && !asks && chosen;
        if (!rows || waits)
            return;
        const forge = &rows.forge;
        if (part == Part.shape && i < forge.shapes.length && !chosen)
        {
            design.shape = forge.shapes[i].id.value;
            turn_ = placeOf(design.shape) == ItemPlace.back ? PI : 0;
        }
        else if (part == Part.material && i < forge.materials.length && known.canFind(forge.materials[i].id.value))
            design.material = forge.materials[i].id.value;
        else if (part == Part.cloth && i < forge.colours.length)
            design.cloth = forge.colours[i].id.value;
        else if (part == Part.edge && i < forge.colours.length)
            design.edge = forge.colours[i].id.value;
        else if (part == Part.sign && i <= forge.signs.length)
            design.sign = i ? forge.signs[i - 1].id.value : 0;
        else if (part == Part.piece && i <= pieces.length)
            choose(i ? pieces[i - 1].id : 0);
        else if (part == Part.name)
            name.begin();
        else if (part == Part.friend && !chosen)
            friend.begin();
        else if (sure)
        {
            isMelt = true;
            strikesAfter = false;
            asked = null;
            wishes ~= Wish(Melt(0, chosen));
        }
        else if (part == Part.act || part == Part.hammer)
            ask(part == Part.hammer);
    }

    private void ask(bool withHammer)
    {
        const rule = rows.forge.rules[0];
        DesignRow whole = design;
        whole.name = name.line.text.strip.idup;
        if (!isPieceName(whole.name, rule.shortestName, rule.longestName))
        {
            fault = ItemResult.badName;
            return name.begin();
        }
        isMelt = false;
        asked = chosen ? null : friend.line.text.strip.idup;
        // the first time one strikes, and later only whoever wants to
        strikesAfter = !asked.length && !chosen && (withHammer || !pieces.length);
        if (!asked.length)
            asked = null;
        wishes ~= chosen ? Wish(Remake(0, chosen, whole)) : asked ? Wish(OfferForge(0, asked, whole)) : Wish(Forge(0, whole));
    }

    private ItemPlace placeOf(uint shape) const
    {
        foreach (ref one; rows.forge.shapes)
            if (one.id.value == shape)
                if (const item = rows.item(one.item.value))
                    return item.place;
        return ItemPlace.init;
    }

    // ---- input

    bool takes(const InputEvent event)
    {
        if (!isOpen)
            return false;
        if (strikes.isOn && event.kind == InputEvent.Kind.keyDown && event.key == Key.escape)
        {
            strikes.skip();
            return true;
        }
        return name.takes(event) || friend.takes(event);
    }

    bool find(WidgetId widget, out size_t number) const
    {
        number = size_t.max;
        foreach (part, all; cells)
            foreach (i, cell; all)
                if (cell == widget)
                    number = part * 100 + i;
        return number != size_t.max || widget == root;
    }

    // ---- what is seen

    /// Where the body is, in pixels. Nothing while the hammer has that place.
    Vec4 portraitPlace(const Ui ui) const
    {
        return strikes.isOn ? Vec4(0, 0, 0, 0) : ui.placeOf(portrait);
    }

    /// A mask is small: the picture comes near and only turns a little from side to side.
    float turn() const { return placeIsFace ? turn_ * (1 - near_) + near_ * 0.7f * sin(seconds_ * 0.8f) : turn_; }
    float near() const { return near_; }
    float seconds() const { return seconds_; }
    private bool placeIsFace() const { return rows && placeOf(design.shape) == ItemPlace.face; }

    uint look() const { return rows ? rows.lookOf(design) : 0; }

    uint colouring() const
    {
        return rows ? rows.colouringOf(design) : 0;
    }

    /// Colours are of a name, of what counts, and of what is less.
    void show(Ui ui, float seconds, float[2] pointer, const Vec4[3] colours)
    {
        if (!isOpen || !rows)
            return;
        enum float round = 16, nearer = 0.5f;           // seconds: once round, and to come near. Ours
        strikes.step(seconds);
        seconds_ += seconds;
        turn_ = (turn_ + seconds * 2 * float(PI) / round) % (2 * float(PI));
        near_ = clamp(near_ + (placeIsFace ? seconds : -seconds) / nearer, 0, 1);
        ui[portrait].shown = !strikes.isOn;
        const forge = &rows.forge;
        bool over(WidgetId cell) { return ui.contains(cell, pointer); }

        void words(Part part, size_t i, string label, bool isChosen, bool may)
        {
            const cell = cells[part][i];
            ui[cell].shown = true;
            ui[ui.part(cell, "label")].text = label;
            ui[ui.part(cell, "label")].colour = isChosen ? colours[1] : may ? colours[0] : colours[2];
            ui[ui.part(cell, "light")].shown = may && over(cell) || isChosen;
        }
        grow(ui, Part.shape, "shapes", "forgeCell", forge.shapes.length, 3);
        foreach (i, ref one; forge.shapes)
            words(Part.shape, i, one.title, one.id.value == design.shape, !chosen);
        grow(ui, Part.material, "materials", "forgeCell", forge.materials.length, 3);
        string lesson;
        foreach (i, ref one; forge.materials)
        {
            const may = known.canFind(one.id.value);
            words(Part.material, i, one.title, one.id.value == design.material, may);
            if (!may && over(cells[Part.material][i]))
                lesson = one.lesson;
        }
        ui[ui.part(root, "lesson")].text = lesson;
        grow(ui, Part.sign, "signs", "forgeCell", forge.signs.length + 1, forge.signs.length + 1);
        words(Part.sign, 0, ui[ui.part(root, "none")].text.idup, !design.sign, true);
        foreach (i, ref one; forge.signs)
            words(Part.sign, i + 1, one.title, one.id.value == design.sign, true);
        foreach (part, chosenColour; [Part.cloth: design.cloth, Part.edge: design.edge])
        {
            const name = part == Part.cloth ? "cloth" : "edge";
            grow(ui, part, name, "swatch", forge.colours.length, forge.colours.length);
            string title;
            foreach (i, ref one; forge.colours)
            {
                const cell = cells[part][i];
                ui[ui.part(cell, "back")].colour = Vec4(one.value.x, one.value.y, one.value.z, 1);
                ui[ui.part(cell, "mark")].shown = one.id.value == chosenColour;
                if (one.id.value == chosenColour && !title || over(cell))
                    title = one.title;
            }
            ui[ui.part(root, name ~ "Title")].text = title;
        }
        showPieces(ui, pointer);
        name.show(ui, seconds);
        ui[friend.root].shown = ui[ui.part(root, "friendWords")].shown = !chosen;
        friend.show(ui, seconds);

        string of(string part) { return ui[ui.part(root, part)].text.idup; }
        const ready = !waits && !strikes.isOn;
        words(Part.act, 0, asks ? of("sure") : chosen ? of("again") : friend.line.text.strip.length ? of("offer") : of("forges"), false, ready);
        words(Part.hammer, 0, of("byHand"), false, ready);
        ui[cells[Part.hammer][0]].shown = !chosen && pieces.length && !friend.line.text.strip.length;
        words(Part.melt, 0, asks ? of("keep") : of("melts"), false, ready);
        ui[cells[Part.melt][0]].shown = chosen > 0;
        ui[ui.part(root, "says")].text = asks ? of("asks") : says ? of(says).replace("{who}", asked) : of("about");
    }

    /// The first cell is for a new one.
    private void showPieces(Ui ui, float[2] pointer)
    {
        const wanted = pieces.length + 1;
        grow(ui, Part.piece, "pieces", "swatch", wanted, 11);
        foreach (i, cell; cells[Part.piece])
        {
            ui[cell].shown = i < wanted;
            if (i >= wanted)
                continue;
            ui[ui.part(cell, "mark")].shown = i ? pieces[i - 1].id == chosen : !chosen;
            ui[ui.part(cell, "label")].shown = !i;
            ui[ui.part(cell, "icon")].shown = i > 0;
            if (!i)
                continue;
            foreach (ref one; rows.forge.shapes)
                if (one.id.value == pieces[i - 1].design.shape)
                    if (const look = rows.look(one.item.value))
                        ui[ui.part(cell, "icon")].picture = AssetId.of(look.picture);
        }
        string title;
        foreach (i, ref one; pieces)
            if (ui.contains(cells[Part.piece][i + 1], pointer) || !title && one.id == chosen)
                title = rows.pieceIn(one.design);
        ui[ui.part(root, "piecesTitle")].text = title;
    }

    /// There are as many cells as rows. The part says where the first one is and how large each is.
    private void grow(Ui ui, Part part, string name, string screen, size_t wanted, size_t inRow)
    {
        enum float gap = 4;
        const first = ui[ui.part(root, name)];
        const offset = first.offset, size = first.size;
        while (cells[part].length < wanted)
        {
            const i = cells[part].length, cell = ui.create(screen, root);
            ui[cell].size = size;
            ui[cell].offset = Vec2(offset.x + i % inRow * (size.x + gap), offset.y - i / inRow * (size.y + gap));
            cells[part] ~= cell;
        }
    }

    void draw(Ui ui, ref FlatVertex[] paint, Vec4 ground) const
    {
        if (!isOpen)
            return;
        drawWindow(ui, paint, root, ground, 2301);
        drawEdge(ui, paint, ui.placeOf(portrait), 2302);
        if (strikes.isOn)
            strikes.draw(paint, ui.placeOf(portrait), ui.unit, ui[ui.part(root, strikes.isDone ? "lies" : "strike")].text);
    }
}
