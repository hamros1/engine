/// The end of a match for the player: what is said across the screen, and then the window with the last seconds.
module engine.client.ending;

import engine.client.banner : Mood;
import engine.client.looks : Looks;
import engine.client.recap : Recap;
import engine.client.view.presentation : Presentation;
import engine.game.events : GameEvent;
import engine.game.unit : UnitId;
import engine.game.world : World;

package struct Ending
{
    private enum float says = 0.8f, shows = 3.2f;       // ours, seconds after the last blow
    private Recap recap;
    private float over = 0;

    void heard(const World world, UnitId own, const Looks looks, const ref GameEvent event)
    {
        recap.heard(world, own, looks, event);
    }

    void observe(const World world, UnitId own, Presentation shown, float seconds)
    {
        recap.watch(world, own);
        if (!recap.isOver)
            return;
        const before = over;
        over += seconds;
        const view = recap.view(shown.looks);
        if (before < says && over >= says)
            shown.say(view.draw ? "NOBODY WINS" : view.won ? "VICTORY" : "DEFEAT", view.draw ? Mood.draw : view.won ? Mood.won : Mood.lost);
        if (before < shows && over >= shows)
            shown.hud.showRecap(view);
    }
}
