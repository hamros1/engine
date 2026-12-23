/// One thing to choose, in any window: its picture, its title and a line under it.
module engine.client.choicecard;

import engine.core.math : Vec2, Vec4;
import engine.scene.frame : AssetId;
import engine.ui.ui : Ui, WidgetId;

/// What stands on a card.
struct Choice
{
    string picture, title, note;
    Vec4 titleColour, noteColour;
    bool pale;                      /// it can no longer be chosen
    bool lights;                    /// under the pointer
}

struct ChoiceCard
{
    WidgetId root;

    this(Ui ui, WidgetId window)
    {
        root = ui.create("bookEntry", window);
    }

    /// At is from the upper left corner of the window.
    void show(Ui ui, Vec2 at, const Choice what, float[2] pointer) const
    {
        ui[root].shown = true;
        ui[root].offset = at;
        const icon = ui.part(root, "icon"), title = ui.part(root, "title"), note = ui.part(root, "note");
        ui[icon].picture = AssetId.of(what.picture);
        ui[icon].alpha = what.pale ? 0.35f : 1;
        ui[title].text = what.title;
        ui[title].colour = what.titleColour;
        ui[note].text = what.note;
        ui[note].colour = what.noteColour;
        ui[ui.part(root, "light")].shown = what.lights && ui.contains(root, pointer);
    }

    void hide(Ui ui) const
    {
        ui[root].shown = false;
    }
}
