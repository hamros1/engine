/// The small buttons in the lower right corner, for the windows that are also in the menu, the red door and the tool to build. After WoW's MainMenuBarMicroButtons:
/// a button looks pressed while its window is open. Places, sizes and pictures are ours.
module engine.client.smallbuttons;

import engine.client.ink : black, leans, mixed, paper, Strip;
import engine.client.menu : Does, Menu;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;
import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : TooltipView;
import std.algorithm : clamp, max, min;

package struct SmallButtons
{
    private enum float gap = 3, fades = 0.2f, pale = 0.3f;     // units, seconds, and how much of it is left in a fight. Ours
    private enum size_t columns = 3;

    private static struct One
    {
        WidgetId root, press, sign;
        string name;
        bool there, open, under;
        float pressed = 0;
    }

    WidgetId root;
    private Menu menu;
    private One[] all;
    private string toWorld, toVillage;
    private float whole = 1;        /// 1 in calm, pale in a fight, 0 where it makes way
    TooltipView tip;                /// the name of the one under the pointer and its key, as WoW writes them

    /// Of the names, those of the first two rows are always there. The rest stand over them, from the right.
    this(Ui ui)
    {
        root = ui.create("smallButtons");
        toWorld = ui[ui.part(root, "toWorld")].text.idup;
        toVillage = ui[ui.part(root, "toVillage")].text.idup;
        foreach (name; ["character", "bags", "spellbook", "talents", "people", "shows", "door", "build"])
        {
            const button = ui.create("smallButton", root);
            One one = {root: button, press: ui.part(button, "press"), sign: ui.part(button, "sign"), name: name};
            ui[one.sign].picture = ui[ui.part(root, name)].picture;
            all ~= one;
        }
    }

    void serve(Menu menu) { this.menu = menu; }

    private Does doesOf(const ref One one) const
    {
        final switch (one.name)
        {
        case "character": return Does.character;
        case "bags": return Does.bags;
        case "spellbook": return Does.spellbook;
        case "talents": return Does.talents;
        case "people": return Does.people;
        case "shows": return Does.shows;
        case "door": return menu.mayGoHome ? Does.home : Does.world;
        case "build": return Does.build;
        }
    }

    /// Which of them it is, or none.
    bool find(WidgetId clicked, out size_t number) const
    {
        foreach (i, ref one; all)
            if (one.root == clicked)
            {
                number = i;
                return true;
            }
        return false;
    }

    /// The same as the row of the menu does.
    void press(Ui ui, size_t number)
    {
        all[number].pressed = 0.1f;
        menu.act(ui, doesOf(all[number]));
    }

    /// Fights: the player does. Then a click there is for the fight or the camera. Beside is where the icons of a selected opponent lie: they matter
    /// more, so where the screen has no room for both these make way. Opened says whether the window of a row is open.
    void show(Ui ui, bool there, bool fights, Vec4 beside, float seconds, float[2] pointer, scope bool delegate(Does) opened)
    {
        tip = TooltipView.init;
        const own = ui.placeOf(root), step = seconds / fades;
        const crowded = own.x < beside.z && own.z > beside.x && own.y < beside.w && own.w > beside.y;
        const goal = crowded ? 0 : fights ? pale : 1;
        whole = clamp(goal, whole - step, whole + step);
        ui[root].alpha = whole;
        ui[root].shown = there && menu && whole > 0;
        if (!ui[root].shown)
            return;
        const size = ui[all[0].root].size;
        size_t rare;                    // of those that are not always there
        foreach (i, ref one; all)
        {
            const always = i < 2 * columns;
            one.there = always || (one.name == "door" ? menu.mayGoHome || menu.mayEnterWorld : menu.mayBuild);
            ui[one.root].shown = one.there;
            ui[one.press].shown = !fights && !crowded;
            if (!one.there)
                continue;
            const column = always ? i % columns : columns - 1 - rare, row = always ? 1 - i / columns : 2;
            if (!always)
                rare++;
            ui[one.root].offset = Vec2(column * (size.x + gap), row * (size.y + gap));
            one.open = opened(doesOf(one));
            one.pressed = max(0, one.pressed - seconds);
            ui[one.sign].offset = one.open || one.pressed > 0 ? Vec2(1, -1) : Vec2(0, 0);
        }
        const rows = rare ? 3 : 2;
        ui[root].size = Vec2(columns * (size.x + gap) - gap, rows * (size.y + gap) - gap);
        const on = ui.clickableAt(pointer);
        foreach (ref one; all)
        {
            one.under = one.there && one.root == on;
            if (one.under)
                tip.title = one.name != "door" ? menu.nameOf(ui, doesOf(one)) : menu.mayGoHome ? toVillage : toWorld;
        }
    }

    /// What it covers, for whatever else would lie there.
    Vec4 place(Ui ui) const { return ui[root].shown ? ui.placeOf(root) : Vec4(0, 0, 0, 0); }

    /// Panels that lean like those of the action bar, but dark, with a thin line. The pictures lie on them.
    void draw(Ui ui, ref FlatVertex[] paint) const
    {
        if (!ui[root].shown)
            return;
        const unit = ui.unit * ui[root].scale;
        foreach (i, ref one; all)
        {
            if (!one.there)
                continue;
            auto box = ui.placeOf(one.root);
            const down = one.open || one.pressed > 0, slant = leans * (box.w - box.y);
            if (down)
                box = box + Vec4(1, 1, 1, 1) * unit;
            const strip = Strip(Vec4(box.x + slant / 2, box.y, box.z - slant / 2, box.w), slant, 0.6f * unit, cast(uint) (2301 + i * 7));
            Vec4 seen(Vec4 colour) { return Vec4(colour.x, colour.y, colour.z, colour.w * whole); }
            strip.draw(paint, seen(black), 0, 1, 1.5f * unit);
            strip.draw(paint, seen(mixed(paper, black, down || one.under ? 0 : 0.65f)), 0, 1, 0.5f * unit);
            strip.draw(paint, seen(mixed(black, paper, down ? 0.30f : one.under ? 0.20f : 0.10f)));
        }
    }

    /// For the tests: the middle of one of them, or nothing.
    float[2] middleOf(Ui ui, string name) const
    {
        foreach (ref one; all)
            if (one.name == name && one.there && ui[root].shown)
            {
                const at = ui.placeOf(one.root);
                return [(at.x + at.z) / 2, (at.y + at.w) / 2];
            }
        return [-1, -1];
    }

    bool looksPressed(string name) const
    {
        foreach (ref one; all)
            if (one.name == name)
                return one.there && one.open;
        return false;
    }
}
