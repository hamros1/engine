/// The thin bar in the window of the character: how far the player is on the way to the next level of the class that they play. Behind it, paler, how far rest would double.
module engine.client.levelbar;

import engine.ui.ui : Ui, WidgetId;
import engine.uimodel.views : LevelView;

package struct LevelBar
{
    private WidgetId level, into, ground, rest, bar;

    /// Root: of that window, which has the parts.
    this(Ui ui, WidgetId root)
    {
        level = ui.part(root, "level");
        into = ui.part(root, "into");
        ground = ui.part(root, "levelGround");
        rest = ui.part(root, "levelRest");
        bar = ui.part(root, "levelBar");
    }

    void show(Ui ui, const LevelView view)
    {
        foreach (part; [level, into, ground])
            ui[part].shown = view.level.length > 0;
        ui[level].text = view.level;
        ui[into].text = view.into;
        const whole = ui[ground].size.x;
        ui[bar].size.x = whole * view.share;
        ui[rest].size.x = whole * view.rested;
        ui[bar].shown = view.level.length && view.share > 0;
        ui[rest].shown = view.level.length && view.rested > view.share;
    }
}
