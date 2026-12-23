/// The cards that are on offer before a round: torn paper with the name on red, over the action bar, and a strip that burns down until they are
/// taken away. The one that the player takes is stamped. Drawn by code, all ours.
module engine.client.cards;

import engine.client.ink;
import engine.client.lettering : chance, stepOf;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import engine.scene.frame : AssetId;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : CardView, OfferView;
import std.algorithm : clamp, max, min;
import std.conv : text;
import std.math : ceil, cos, sin;
import std.string : toUpper;

package struct Cards
{
    private enum Vec4 red = Vec4(0.80f, 0.10f, 0.10f, 1);
    private enum float comes = 0.16f, apart = 0.05f, lands = 0.12f, hurries = 3;    /// seconds
    private enum float gap = 9, lift = 9;                                          /// in units

    private static struct Card
    {
        WidgetId root, icon, words, key;
        CardView view;
        string title;
        float taken = 0;            /// seconds since it was stamped, or 0
    }

    private WidgetId root;
    private Card[] cards;
    private size_t count;           /// so many are there now
    private float age = 0, clock = 0, left = 0, total = 0;

    this(Ui ui)
    {
        root = ui.create("cards");
    }

    /// The talent on the one with this number, or 0.
    uint at(size_t number) const
    {
        return number < count ? cards[number].view.talent : 0;
    }

    bool isTaken(size_t number) const
    {
        return number < count && cards[number].view.taken;
    }

    bool find(WidgetId clicked, out size_t number) const
    {
        foreach (i, ref card; cards[0 .. count])
            if (card.root == clicked)
            {
                number = i;
                return true;
            }
        return false;
    }

    /// KeyOf gives the key that takes the one with this number.
    void show(Ui ui, const ref OfferView offer, float seconds, scope string delegate(size_t number) keyOf)
    {
        clock += seconds;
        age = !offer.cards.length || !count || cards[0].view.talent != offer.cards[0].talent ? 0 : age + seconds;
        left = offer.left;
        total = offer.total;
        count = offer.cards.length;
        ui[root].shown = count > 0;
        while (cards.length < count)
        {
            Card card = {root: ui.create("card", root)};
            static foreach (part; ["icon", "words", "key"])
                mixin("card." ~ part) = ui.part(card.root, part);
            cards ~= card;
        }
        foreach (i, ref card; cards)
        {
            ui[card.root].shown = i < count;
            if (i >= count)
            {
                card.taken = 0;
                continue;
            }
            const now = &offer.cards[i];
            card.taken = now.taken ? (card.view.talent == now.talent && card.view.taken ? card.taken + seconds : 1e-3f) : 0;
            if (card.view.title != now.title)
                card.title = now.title.toUpper;
            card.view = *now;
            const wide = ui[card.root].size.x + gap, first = (ui[root].size.x - count * wide + gap) / 2;
            const here = clamp((age - i * apart) / comes, 0, 1), below = (1 - here) * (1 - here) * 60;
            ui[card.root].offset = Vec2(first + i * wide, (now.taken ? lift : 0) - below);
            ui[card.root].alpha = here;
            ui[card.icon].picture = AssetId.of(now.picture);
            ui[card.words].text = now.text;
            ui[card.words].colour = black;
            ui[card.key].text = keyOf(i);
            ui[card.key].colour = paper;
        }
    }

    void draw(Ui ui, ref FlatVertex[] paint, float unquiet) const
    {
        if (!count)
            return;
        const whole = ui.placeOf(root), one = (whole.w - whole.y) / ui[root].size.y;
        bool any;
        foreach (ref card; cards[0 .. count])
            any |= card.view.taken;
        foreach (i, ref card; cards[0 .. count])
            if (ui[card.root].alpha > 0)
                drawCard(ui, paint, card, cast(uint) i, one, any && !card.view.taken);
        drawTime(ui, paint, whole, one, unquiet);
    }

    private static void drawCard(Ui ui, ref FlatVertex[] paint, const ref Card card, uint number, float one, bool other)
    {
        const box = ui.placeOf(card.root), seed = number * 101 + 311;
        const sheet = Strip(box, 9 * one, 4 * one, seed);
        sheet.draw(paint, black, 0, 1, (card.view.taken ? 7 : 4.5f) * one);
        sheet.draw(paint, other ? mixed(paper, black, 0.32f) : paper);
        const icon = ui.placeOf(card.icon), key = ui.placeOf(card.key);
        Strip(icon, 0, 1.5f * one, seed + 1).draw(paint, black, 0, 1, 4 * one);
        Strip(key, 5 * one, 1.5f * one, seed + 2).draw(paint, black, 0, 1, 3 * one);

        enum float letters = 17;
        float width = 0;
        foreach (dchar code; card.title)
            width += stepOf(code) * letters * one;
        const strip = Strip(Vec4(box.x + 12 * one, box.y - 14 * one, box.x + 34 * one + width, box.y + 13 * one), 9 * one, 3 * one, seed + 3);
        const ground = other ? mixed(red, black, 0.35f) : red;
        strip.draw(paint, black, 0, 1, 4 * one);
        strip.draw(paint, ground);
        strip.tear(paint, ground, 1, 13 * one);
        write(paint, card.title, Vec2(box.x + 24 * one, box.y - 0.5f * one), letters * one, -1, paper, seed);
        if (card.taken > 0)
            seal(paint, Vec2(box.z - 33 * one, box.w - 29 * one), 24 * one, min(1, card.taken / lands), card.title[0 .. 1], seed);
    }

    /// The stamp comes down large and leaves a red ring with the first letter of the name.
    private static void seal(ref FlatVertex[] paint, Vec2 middle, float reach, float down, const(char)[] letter, uint seed)
    {
        enum parts = 22;
        const size = reach * (1 + 1.4f * (1 - down) * (1 - down));
        Vec2 rim(int i, float share)
        {
            const turn = i % parts * 6.2831853f / parts;
            return middle + Vec2(cos(turn), sin(turn)) * (size * (share + 0.09f * (chance(seed + i % parts * 3 + cast(uint)(share * 10)) - 0.5f)));
        }
        foreach (i; 0 .. parts)
        {
            triangle(paint, rim(i, 1), rim(i + 1, 1), rim(i, 0.80f), red);
            triangle(paint, rim(i, 0.80f), rim(i + 1, 1), rim(i + 1, 0.80f), red);
        }
        stamped(paint, letter, middle, size * 1.05f, seed);
    }

    /// Without the black edge that letters have on the picture.
    private static void stamped(ref FlatVertex[] paint, const(char)[] letter, Vec2 middle, float height, uint seed)
    {
        import engine.client.lettering : brush, letterOf, Triangle;
        Triangle[] shape;
        const form = letterOf(letter[0]);
        brush(shape, form, 0.02f, 1, 0.012f, seed);
        foreach (ref one; shape)
        {
            foreach (ref corner; one)
                corner = middle + Vec2(corner.x - form.width / 2 - (corner.y - 0.5f) * 0.12f, corner.y - 0.5f) * height;
            triangle(paint, one[0], one[1], one[2], red);
        }
    }

    /// The seconds, and a strip that grows shorter. Both turn red at the end.
    private void drawTime(Ui ui, ref FlatVertex[] paint, Vec4 whole, float one, float unquiet) const
    {
        const from = ui.placeOf(cards[0].root).x, to = ui.placeOf(cards[count - 1].root).z;
        const share = total > 0 ? clamp(left / total, 0, 1) : 0, late = left < hurries;
        const strip = Strip(Vec4(from + 40 * one, whole.y + 6 * one, to, whole.y + 18 * one), 7 * one, 2 * one, drawing(83, clock, late && unquiet > 0));
        const colour = late ? red : paper;
        strip.draw(paint, black, 0, 1, 4 * one);
        strip.draw(paint, mixed(colour, black, 0.75f));
        strip.draw(paint, colour, 0, share);
        if (share > 0)
            strip.tear(paint, colour, share, 7 * one);
        write(paint, text(cast(int) ceil(max(0, left))), Vec2(from + 16 * one, whole.y + 12 * one), 27 * one, 0, colour, 19);
    }
}
