/// The window of the forge: one's own body with everything on it that one chooses, and the pieces that one has. It only gathers wishes, and what came of
/// them the server says. docs/PLANS.md, section 65.
module engine.client.forge;

import engine.client.forge.cells;
import engine.client.forge.strikes;
import engine.client.forge.written;
import engine.client.goods : Wish;
import engine.client.goods.character : portraitName;
import engine.client.goods.rows : GoodsRows;
import engine.client.goodsnews : OwnGoods;
import engine.client.windowink : drawEdge, drawWindow;
import engine.core.input : InputEvent, Key;
import engine.core.math : Vec2, Vec3, Vec4;
import engine.game.itemdefs : ItemPlace;
import engine.protocol.forge : DesignRow, Forge, ForgedRow, isPieceName, Melt, OfferForge, Remake;
import engine.protocol.items : ItemResult, ItemRow, SetRow, UseItem;
import engine.protocol.names : tidyName;
import engine.protocol.social : SocialResult;
import engine.scene.flat : FlatVertex;
import engine.scene.frame : AssetId;
import engine.ui.ui : Ui, WidgetId;
import std.algorithm : canFind, clamp, countUntil, map;
import std.array : array, replace;
import std.math : PI, sin;
import std.conv : text;
import std.string : strip;

final class ForgeWindow
{
    /// What can be clicked, a hundred numbers for each kind.
    enum Part : ubyte { shape = 1, material, cloth, edge, sign, piece, name, friend, act, hammer, melt, body_ }

    static size_t numberOf(Part part, size_t i = 0)
    {
        return part * 100 + i;
    }

    /// What the great button does now.
    enum Does : ubyte { nothing, forge, offer, anew, wear }

    WidgetId root;
    bool isOpen;
    Wish[] wishes;                          /// until whoever sends them has taken them
    DesignRow design;                       /// what is chosen now, without its name
    Strikes strikes;
    uint smith;                             /// who forges, on the screen, or 0
    Vec3 smithAt, hitAt;                    /// where they stand, and where the strikes fall
    string strikeWords, nameOfPiece;        /// what is written while one strikes, and over what has become of it
    string own;                             /// the name of whoever plays
    private const(GoodsRows)* rows;
    private string nameWords;
    private const(ForgedRow)[] pieces;
    private const(uint)[] known;            /// materials
    private ulong chosen;                   /// the piece that is made anew, or 0
    private const(ItemRow)[] items;
    private const(SetRow)[] sets;
    private uint waits;                     /// the number of the request that is on its way, or 0
    private Does doing;                     /// and what it asks for. Nothing: to melt
    private const(ulong)[] had;             /// the pieces before a new one was asked for
    private bool comes;                     /// it has been made, and is not among the pieces yet
    private Steady steady;                  /// the great buttons
    private bool asks, strikesAfter;
    private DesignRow offered;              /// what the friend was asked about last, and has not refused
    private string asked;                   /// and who that is, or null
    private string says;
    string[3] wrong;                        /// what is wrong, for the player: beside the name, beside the friend and under the buttons
    private float risen = 1;                /// the colours of the chosen piece, 0 to 1
    private WidgetId portrait;
    private WidgetId[][Part.max + 1] cells;
    private Written name, friend;
    private float turn_ = 0, seconds_ = 0, near_ = 0;

    this(Ui ui)
    {
        root = ui.create("forge");
        portrait = ui.part(root, "portrait");
        nameWords = ui[ui.part(root, "nameRule")].text.idup;
        strikeWords = ui[ui.part(root, "strike")].text.idup;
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
        asks = strikesAfter = comes = false;
        wrong[] = null;
        risen = 1;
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
        const at = pieceAt(chosen), wasBlack = at < pieces.length && pieces[at].isBlack;
        pieces = goods.forged;
        known = goods.materials;
        items = goods.items;
        sets = goods.sets;
        const now = pieceAt(chosen);
        if (wasBlack && now < pieces.length && !pieces[now].isBlack)
        {
            risen = 0;                      // it is worn for the first time
            says = "worn";
        }
        arrive();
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

    /// Whether it was about a wish of this window. Then it says itself what is wrong, beside what is wrong.
    bool answered(uint request, ItemResult result)
    {
        if (!waits || request != waits)
            return false;
        waits = 0;
        if (result == ItemResult.done)
        {
            comes = doing == Does.forge;
            if (doing != Does.wear)
                says = [Does.nothing: "gone", Does.forge: "done", Does.offer: "asked", Does.anew: "changed"][doing];
            if (comes && strikesAfter)
                strike(rows.titleIn(whole));
            arrive();
            return true;
        }
        const offers = doing == Does.offer;
        if (offers)
            asked = null;
        if (result == ItemResult.badName || result == ItemResult.takenName)
            wrong[0] = result == ItemResult.takenName ? rows.answer(result) : nameRule;
        else if (!offers || result != ItemResult.notThere)      // what is wrong with the friend is said by name: see told
            wrong[2] = rows.answer(result);
        return true;
    }

    /// What the server says about somebody else, in the words of the chat.
    void told(SocialResult result, string words)
    {
        const about = doing == Does.offer && waits;
        if (!about && !asked.length)
            return;
        if (result == SocialResult.forgedFor)
        {
            says = "theirs";
            if (strikesAfter && isOpen)
                strike(rows.titleIn(offered));
        }
        else if (about || result == SocialResult.forgeDeclined || result == SocialResult.forgeTooFar || result == SocialResult.lacksRoom || result == SocialResult.cannotSave)
        {
            wrong[1] = words;
            says = null;
            asked = null;                   // one may ask again
        }
    }

    private void strike(string what)
    {
        leave();
        nameOfPiece = what;
        strikesAfter = false;
        strikes.begin();
    }

    /// The new piece is among one's own: from now on it is the chosen one, so that a second click makes no second piece.
    private void arrive()
    {
        if (!comes)
            return;
        foreach (ref one; pieces)
            if (!had.canFind(one.id) && one.maker == own)
            {
                const words = says;
                comes = false;
                choose(one.id);
                says = words;
                return;
            }
    }

    private size_t pieceAt(ulong id) const
    {
        const at = pieces.countUntil!(one => one.id == id);
        return at < 0 ? size_t.max : at;
    }

    /// With the name that stands there now.
    private DesignRow whole() const
    {
        return DesignRow(design.tupleof[0 .. $ - 1], name.line.text.strip.idup);
    }

    private string to() const { return tidyName(friend.line.text.strip.idup); }

    /// From the press until the answer is seen. A second click in the same picture asks for nothing.
    private bool isBusy() const { return waits || comes || wishes.length > 0; }

    /// After an answer nothing more can be asked for until something is changed.
    Does does() const
    {
        if (isBusy || !rows)
            return Does.nothing;
        const at = pieceAt(chosen);
        if (at < pieces.length)
            return whole != pieces[at].design ? Does.anew : pieces[at].isBlack ? Does.wear : Does.nothing;
        return !to.length ? Does.forge : asked == to && offered == whole ? Does.nothing : Does.offer;
    }

    // ---- choosing

    /// One of the pieces, or 0 for a new one.
    private void choose(ulong piece)
    {
        says = null;
        wrong[] = null;
        risen = 1;
        const at = pieces.countUntil!(one => one.id == piece);
        chosen = at < 0 ? 0 : piece;
        asks = false;
        if (!chosen)
            asked = null;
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
        if ((part == Part.act || part == Part.hammer || part == Part.melt) && !steady.isOver)
            return;
        const sure = asks && part == Part.act;
        asks = part == Part.melt && !asks && chosen;
        if (!rows || isBusy || strikes.isOn)
            return;
        wrong[] = null;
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
            doing = Does.nothing;
            wishes ~= Wish(Melt(0, chosen));
        }
        else if (part == Part.act || part == Part.hammer)
            ask(does, part == Part.hammer);
    }

    private void ask(Does what, bool withHammer)
    {
        if (what == Does.nothing)
            return;
        const rule = rows.forge.rules[0];
        const all = whole;
        if (what != Does.wear && !isPieceName(all.name, rule.shortestName, rule.longestName))
        {
            wrong[0] = nameRule;
            return name.begin();
        }
        leave();
        doing = what;
        had = pieces.map!(one => one.id).array;
        // One strikes until one has a piece of one's own making, and later whenever one wants to. What friends have made does not count
        strikesAfter = (what == Does.forge || what == Does.offer) && (withHammer || !pieces.canFind!(one => one.maker == own));
        if (what == Does.offer)
        {
            asked = to;
            offered = all;
        }
        wishes ~= what == Does.wear ? Wish(UseItem(0, chosen)) : what == Does.anew ? Wish(Remake(0, chosen, all)) : what == Does.offer ? Wish(OfferForge(0, asked, all)) : Wish(Forge(0, all));
    }

    private string nameRule() const
    {
        const rule = rows.forge.rules[0];
        return nameWords.replace("{least}", text(rule.shortestName)).replace("{most}", text(rule.longestName));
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

    /// Where the body is, in pixels.
    Vec4 portraitPlace(const Ui ui) const { return ui.placeOf(portrait); }

    /// What has its colours now: all of them, or as far up as they have risen. A piece that nobody has worn is black.
    float colours() const
    {
        const at = pieceAt(chosen);
        return at < pieces.length && pieces[at].isBlack && whole == pieces[at].design ? 0 : risen;
    }

    ItemPlace place() const { return rows ? placeOf(design.shape) : ItemPlace.init; }

    /// A mask is small: the picture comes near and only turns a little from side to side.
    float turn() const { return placeIsFace ? turn_ * (1 - near_) + near_ * 0.7f * sin(seconds_ * 0.8f) : turn_; }
    float near() const { return near_; }
    float seconds() const { return seconds_; }
    private bool placeIsFace() const { return rows && placeOf(design.shape) == ItemPlace.face; }

    uint look() const { return rows ? rows.lookOf(design) : 0; }
    uint colouring() const { return rows ? rows.colouringOf(design) : 0; }

    /// Colours are of a name, of what counts, and of what is less. Bad is the colour of what is wrong.
    void show(Ui ui, float seconds, float[2] pointer, const Vec4[3] colours, Vec4 bad)
    {
        if (!isOpen || !rows)
            return;
        enum float round = 16, nearer = 0.5f, rises = 1;    // seconds: once round, to come near, and until all of it has its colours. Ours
        seconds_ += seconds;
        turn_ = (turn_ + seconds * 2 * float(PI) / round) % (2 * float(PI));
        near_ = clamp(near_ + (placeIsFace ? seconds : -seconds) / nearer, 0, 1);
        risen = clamp(risen + seconds / rises, 0, 1);
        const forge = &rows.forge;
        bool over(WidgetId cell) { return ui.contains(cell, pointer); }
        string of(string part) { return ui[ui.part(root, part)].text.idup; }

        void picture(Part part, size_t i, string file, string label, bool isChosen, bool may, ref string title)
        {
            if (showPicture(ui, cells[part][i], file, isChosen, may, over(cells[part][i]), colours) && (over(cells[part][i]) || !title))
                title = label;
        }
        void grow(Part part, string name, size_t wanted, size_t inRow) { .grow(ui, root, cells[part], name, wanted, inRow); }
        void heading(string part, string title) { ui[ui.part(root, part)].text = title; }
        string title;
        grow(Part.shape, "shapes", forge.shapes.length, 3);
        foreach (i, ref one; forge.shapes)
            if (const look = rows.look(one.item.value))
                picture(Part.shape, i, look.picture, one.title, one.id.value == design.shape, !chosen, title);
        heading("shapeTitle", title);
        title = null;
        grow(Part.material, "materials", forge.materials.length, 3);
        string lesson;
        foreach (i, ref one; forge.materials)
        {
            const may = known.canFind(one.id.value);
            picture(Part.material, i, one.picture, one.title, one.id.value == design.material, may, title);
            if (!may && over(cells[Part.material][i]))
                lesson = one.lesson;
        }
        heading("materialTitle", title);
        title = null;
        grow(Part.sign, "signs", forge.signs.length + 1, forge.signs.length + 1);
        picture(Part.sign, 0, null, of("none"), !design.sign, true, title);
        ui[ui.part(cells[Part.sign][0], "label")].shown = true;
        ui[ui.part(cells[Part.sign][0], "label")].text = of("none");
        foreach (i, ref one; forge.signs)
            picture(Part.sign, i + 1, one.picture, one.title, one.id.value == design.sign, true, title);
        heading("signTitle", title);
        foreach (part, chosenColour; [Part.cloth: design.cloth, Part.edge: design.edge])
        {
            const name = part == Part.cloth ? "cloth" : "edge";
            grow(part, name, forge.colours.length, 6);
            title = null;
            foreach (i, ref one; forge.colours)
            {
                picture(part, i, null, one.title, one.id.value == chosenColour, true, title);
                ui[ui.part(cells[part][i], "back")].colour = Vec4(one.value.x, one.value.y, one.value.z, 1);
            }
            heading(name ~ "Title", title);
        }
        showPieces(ui, pointer, colours);
        name.show(ui, seconds);
        ui[friend.root].shown = ui[ui.part(root, "friendWords")].shown = !chosen;
        friend.show(ui, seconds);

        void button(Part part, string label, bool shown, bool may) { showButton(ui, cells[part][0], label, shown, may, over(cells[part][0]), colours); }
        const now = does, free = !isBusy && !strikes.isOn;
        steady.follow(free, asks, seconds);
        static immutable string[Does.max + 1] names = ["again", "forges", "offer", "again", "wear"];
        const act = now == Does.nothing && !chosen ? to.length ? "offer" : "forges" : names[now];
        button(Part.act, asks ? of("sure") : of(act), true, free && (asks || now != Does.nothing));
        button(Part.hammer, of("byHand"), !chosen && pieces.canFind!(one => one.maker == own), free && now != Does.nothing);
        button(Part.melt, asks ? of("keep") : of("melts"), chosen > 0, free);
        foreach (i, part; ["nameWrong", "friendWrong"])
        {
            ui[ui.part(root, part)].text = wrong[i];
            ui[ui.part(root, part)].colour = bad;
        }
        const words = ui.part(root, "says");
        ui[words].text = asks ? meltQuestion(&of, items, sets, chosen) : wrong[2].length ? wrong[2] : lesson.length ? lesson : says ? of(says).replace("{who}", asked) : of("about");
        ui[words].colour = wrong[2].length && !asks ? bad : colours[1];
    }

    /// The first cell is for a new one.
    private void showPieces(Ui ui, float[2] pointer, const Vec4[3] colours)
    {
        const wanted = pieces.length + 1;
        grow(ui, root, cells[Part.piece], "pieces", wanted, 11);
        foreach (i, cell; cells[Part.piece])
        {
            ui[cell].shown = i < wanted;
            if (i >= wanted)
                continue;
            ui[ui.part(cell, "mark")].shown = i ? pieces[i - 1].id == chosen : !chosen;
            ui[ui.part(cell, "mark")].colour = colours[1];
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

    void draw(Ui ui, ref FlatVertex[] paint, Vec4 ground) const
    {
        if (!isOpen)
            return;
        drawWindow(ui, paint, root, ground, 2301);
        drawEdge(ui, paint, ui.placeOf(portrait), 2302);
    }
}
