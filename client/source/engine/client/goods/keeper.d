/// What the player owns, between the connection and the windows: it makes the view of what the server said last, and sends the wishes one by one. Nothing is
/// shown as done before the server says so; what waits for an answer is pale.
module engine.client.goods.keeper;

import engine.client.deedrows : DeedLine;
import engine.client.goodsnews : OwnGoods;
import engine.client.goods.rows;
import engine.client.looks : Looks;
import engine.client.online : Online;
import engine.client.play : Play;
import engine.game.defs : ClassId;
import engine.protocol.items;
import engine.uimodel.goods;
import std.algorithm : canFind, countUntil;
import std.array : replace;
import std.sumtype : match;

package(engine.client) final class Keeper
{
    private Online online;
    private uint last;                      /// the number of the last request
    private ulong[uint] waits;              /// by request: the thing that it is about, or 0
    private GoodsView view;
    private uint told = uint.max, toldForge = uint.max;     /// how much of what the server said is in the view, and in the window of the forge
    private ClassId of;                     /// whose colours it has
    private bool changed;

    this(Online online)
    {
        this.online = online;
    }

    /// Says what came of the wishes, and sends the new ones.
    void follow(Play play)
    {
        auto windows = &play.presentation.hud.windows;
        const rows = &play.presentation.looks.goods;
        if (toldForge != online.client.goods.told)
        {
            toldForge = online.client.goods.told;
            windows.forge.own = online.client.world.units[online.view.number(play.own)].name;
            windows.forge.tell(online.client.goods, *rows);
        }
        foreach (one; online.client.goods.learned)
            foreach (ref row; rows.forge.materials)
                if (row.id.value == one && row.mission)     // what a form gives is said with the form
                    windows.chat.note(play.presentation.looks.deeds.text(DeedLine.material).replace("{what}", row.title));
        online.client.goods.learned = null;
        foreach (ref one; online.client.goods.answers)
        {
            changed |= waits.remove(one.request);
            if (!windows.forge.answered(one.request, one.result) && one.result != ItemResult.done)
                play.presentation.hud.error(rows.answer(one.result));
        }
        online.client.goods.answers = null;
        foreach (wish; windows.goods.wishes)
            wish.match!((SaveSet one) => send(keeping(one)), (one) => send(one));
        foreach (wish; windows.forge.wishes)
        {
            wish.match!(one => send(one));
            windows.forge.sent(last);
        }
        windows.goods.wishes = windows.forge.wishes = null;
    }

    private void send(T)(T wish)
    {
        wish.request = ++last;
        static if (is(typeof(wish.id)))
            waits[last] = wish.id;
        else
            waits[last] = 0;
        changed = true;
        online.send(wish);
    }

    /// With the spirits and the vow that they have chosen now, for both grounds.
    private SaveSet keeping(SaveSet wish) const
    {
        wish.inMatches = online.client.whole.matches.dup;
        wish.onMissions = online.client.whole.missions.dup;
        return wish;
    }

    GoodsView viewOf(Play play)
    {
        const now = play.world.unit(play.own).class_;
        if (told != online.client.goods.told || of != now || changed)
        {
            told = online.client.goods.told;
            of = now;
            changed = false;
            view = viewFrom(online.client.goods, play.presentation.looks, now, waits.values);
        }
        return view;
    }
}

GoodsView viewFrom(const ref OwnGoods goods, const ref Looks looks, ClassId class_, const ulong[] waits)
{
    const rows = &looks.goods;
    const own = looks.glowOf(class_);
    GoodsView view = {told: goods.told > 0, waiting: goods.waiting};

    ThingView thingOf(uint item)
    {
        ThingView thing = {item: item};
        const def = rows.item(item), look = rows.look(item);
        thing.known = def && look;
        if (!thing.known)
            return thing;
        thing.wears = cast(ubyte) def.place;
        thing.look = def.look.value;
        thing.title = look.title;
        thing.text = look.text;
        thing.source = look.source;
        thing.picture = look.picture;
        const quality = &rows.quality(def.quality);
        thing.word = quality.word;
        thing.seal = quality.seal;
        thing.frame = quality.frame;
        thing.colour = quality.own ? own : looks.colours[quality.colour.value - 1].value;
        thing.thoughts = rows.thoughtsOf(item);
        if (const style = rows.shimmer(quality.shimmer))
            thing.shine = ShineView(style.own ? own : looks.colours[style.colour.value - 1].value, looks.colours[style.light.value - 1].value,
                style.passMs, style.restMs, style.width, style.pulse, style.once, style.turnMs);
        else
            thing.shine = ShineView(thing.colour);
        return thing;
    }

    /// The thing whose own look this is.
    uint whose(uint look)
    {
        foreach (ref row; rows.items)
            if (row.look && row.look.value == look)
                return row.id.value;
        return 0;
    }

    foreach (ref row; goods.items)
    {
        auto thing = thingOf(row.item);
        thing.id = row.id;
        thing.box = row.spot.box;
        thing.slot = row.spot.slot;
        thing.count = row.count;
        thing.waits = waits.canFind(row.id);
        foreach (ref one; goods.forged)
            if (one.id == row.id)
            {
                thing.title = rows.titleIn(one.design);
                thing.look = rows.lookOf(one.design);
                thing.colouring = rows.colouringOf(one.design);
                thing.maker = one.maker;
                thing.material = rows.materialIn(one.design);
            }
        if (row.look)
        {
            thing.colouring = 0;
            thing.look = row.look;
            if (const other = rows.look(whose(row.look)))
                thing.shownAs = other.title;
        }
        if (row.spot.box == Box.bagPlaces && row.spot.slot < view.rooms.length)
            if (const def = rows.item(row.item))
                view.rooms[row.spot.slot] = def.room;
        view.things ~= thing;
    }
    foreach (look; goods.looks)
        if (const item = whose(look))
            view.wardrobe ~= thingOf(item);
    foreach (ref row; goods.sets)
    {
        const icon = rows.look(row.icon);
        SetView one = {number: row.number, name: row.name, icon: row.icon, picture: icon ? icon.picture : "", isWorn: true, isWhole: true};
        size_t worn;
        foreach (ref piece; row.pieces)
        {
            const at = goods.items.countUntil!(thing => thing.id == piece.id);
            one.isWhole &= at >= 0;
            one.isWorn &= at >= 0 && goods.items[at].spot == Spot(Box.worn, piece.place) && goods.items[at].look == piece.look;
        }
        foreach (ref thing; goods.items)
            worn += thing.spot.box == Box.worn;
        one.isWorn &= worn == row.pieces.length;
        view.sets ~= one;
    }
    return view;
}
