/// The windows for what the player owns: the bags, the character with the wardrobe and the sets, and the thing on the pointer. They show what the server said
/// last, and only gather wishes.
module engine.client.goods;

import engine.client.goods.bagwindow : BagWindow;
import engine.client.goods.character : CharacterWindow;
import engine.client.goods.sets : SetsPanel;
import engine.client.goods.wardrobe : Wardrobe;
import engine.client.spot : Spot;
import engine.core.input : InputEvent;
import engine.core.math : Vec2, Vec4;
import engine.protocol.forge : Forge, Melt, OfferForge, Remake;
import engine.protocol.items : Box, MoveItem, SaveSet, ShowLook, SortBags, UseItem, WearSet;
import wire = engine.protocol.items;
import engine.scene.frame : AssetId;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.goods : GoodsView, ThingView;
import std.math : isNaN;
import std.sumtype : SumType;

/// The number of its request is given by whoever sends it.
alias Wish = SumType!(MoveItem, UseItem, SortBags, ShowLook, SaveSet, WearSet, Forge, Remake, Melt, OfferForge);

struct Goods
{
    BagWindow bags;
    CharacterWindow character;
    Wish[] wishes;                      /// until whoever sends them has taken them
    ulong lifted;                       /// what hangs on the pointer
    private WidgetId carried;
    private GoodsView view;

    this(Ui ui)
    {
        bags = BagWindow(ui);
        character = CharacterWindow(ui);
        carried = ui.create("carried");
    }

    bool isOpen() const
    {
        return bags.isOpen || character.isOpen;
    }

    void close(Ui ui)
    {
        bags.open(ui, false);
        character.open(ui, false);
        lifted = 0;
    }

    void toggleBags(Ui ui)
    {
        bags.open(ui, !bags.isOpen);
    }

    void toggleCharacter(Ui ui)
    {
        character.open(ui, !character.isOpen);
    }

    Spot find(WidgetId clicked) const
    {
        size_t number;
        if (bags.find(clicked, number))
            return Spot(Spot.Kind.bags, number);
        if (character.find(clicked, number))
            return Spot(Spot.Kind.character, number);
        return Spot.init;
    }

    /// The place of the cell there, or none.
    private wire.Spot placeAt(Spot spot) const
    {
        if (spot.kind == Spot.Kind.bags && spot.slot < bags.cells.length)
            return wire.Spot(cast(Box) bags.cells[spot.slot].box, bags.cells[spot.slot].slot);
        if (spot.kind == Spot.Kind.character && spot.slot < character.cells.length)
            return wire.Spot(cast(Box) character.cells[spot.slot].box, character.cells[spot.slot].slot);
        return wire.Spot.init;
    }

    /// Null where nothing lies.
    private const(ThingView)* thingAt(Spot spot) const return
    {
        const where = placeAt(spot);
        return where.box ? view.at(where.box, where.slot) : null;
    }

    bool mayLift(Spot spot) const
    {
        const thing = thingAt(spot);
        return thing && thing.known && !thing.waits;
    }

    void lift(Spot spot)
    {
        if (mayLift(spot))
            lifted = thingAt(spot).id;
    }

    /// Anywhere but on a place it only goes back.
    void drop(Spot spot)
    {
        const where = placeAt(spot);
        const thing = view.thing(lifted);
        if (where.box && thing && (thing.box != where.box || thing.slot != where.slot))
            wishes ~= Wish(MoveItem(0, lifted, where));
        lifted = 0;
    }

    /// Elsewhere was clicked: the name of a set no longer has the keyboard.
    void leave()
    {
        character.sets.leave();
    }

    void press(Ui ui, Spot spot, bool right)
    {
        const thing = thingAt(spot);
        if (right)
        {
            if (thing && thing.wears && mayLift(spot))
                wishes ~= Wish(UseItem(0, thing.id));
            return;
        }
        if (spot.kind == Spot.Kind.bags)
        {
            if (spot.slot == BagWindow.sort)
                wishes ~= Wish(SortBags());
            return;
        }
        auto sets = &character.sets;
        if (spot.slot < character.cells.length)
            character.wardrobe.choose(cast(ubyte)(spot.slot + 1));
        else if (const look = character.wardrobe.at(spot.slot))
        {
            if (const worn = view.at(Box.worn, cast(ubyte)(character.wardrobe.place - 1)))
                wishes ~= Wish(ShowLook(0, worn.id, look.look));
        }
        else if (const number = sets.at(spot.slot))
            sets.choose(number);
        else if (const wanted = sets.wanted(spot.slot))
            wishes ~= Wish(WearSet(0, wanted));
        else if (spot.slot == CharacterWindow.wardrobeButton || spot.slot == CharacterWindow.setsButton)
            character.togglePanel(ui, spot.slot == CharacterWindow.setsButton);
        else if (spot.slot == Wardrobe.more)
            character.wardrobe.turnPage();
        else
        {
            SaveSet saved;
            if (sets.press(spot.slot, saved))
                wishes ~= Wish(saved);
        }
    }

    bool takes(const InputEvent event)
    {
        return character.isOpen && character.sets.takes(event);
    }

    /// Colours are of what is written, of what counts, and of what is less.
    void show(Ui ui, const ref GoodsView now, float[2] pointer, float seconds, const Vec4[3] colours)
    {
        view = GoodsView(now.told, now.things.dup, now.rooms, now.waiting, now.wardrobe.dup, now.sets.dup, now.sockets);
        const thing = view.thing(lifted);
        if (!thing)
            lifted = 0;
        bags.show(ui, view, lifted, pointer);
        character.show(ui, view, lifted, pointer, seconds, colours);
        ui[carried].shown = thing && !isNaN(pointer[0]);
        if (!thing)
            return;
        ui[ui.part(carried, "icon")].picture = AssetId.of(thing.picture);
        ui[carried].offset = Vec2(pointer[0], -pointer[1]) * (1 / ui.unit);
    }

    /// What the pointer is on, and where in the window that is. Null for nothing, and while something hangs on the pointer.
    uint socketUnder(const Ui ui, float[2] pointer) const
    {
        return lifted ? 0 : character.socketUnder(ui, view, pointer);
    }

    const(ThingView)* under(const Ui ui, float[2] pointer, out Vec4 place) const return
    {
        if (lifted || !isOpen)
            return null;
        const root = ui.clickableAt(pointer);
        const spot = root ? find(root) : Spot.init;
        if (!spot)
            return null;
        place = ui.placeOf(root);
        const thing = thingAt(spot);
        return thing ? thing : spot.kind == Spot.Kind.character ? character.wardrobe.at(spot.slot) : null;
    }
}
