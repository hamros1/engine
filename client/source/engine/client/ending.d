/// How a match begins and ends for the player: the count across the screen, and at the end the result and the window with the last seconds.
module engine.client.ending;

import engine.client.banner : Mood;
import engine.client.looks : Looks;
import engine.client.recap : Recap;
import engine.client.view.presentation : Presentation;
import engine.game.events : GameEvent;
import engine.game.unit : UnitId;
import engine.game.defs : MatchEnd;
import engine.game.rounds : modeOf;
import engine.game.world : World;
import engine.protocol.messages : MatchPhase, MatchState;
import engine.uimodel.views : RecapView;
import std.algorithm : max;
import std.conv : text;
import std.math : ceil;

package struct Ending
{
    private enum float says = 0.8f, shows = 3.2f;       // ours, seconds after the last blow
    private Recap recap;
    private float over = 0;
    private float down = -1;                            // seconds since they fell where one comes back, or -1
    private RecapView fall;

    void heard(const World world, UnitId own, const Looks looks, const ref GameEvent event)
    {
        recap.heard(world, own, looks, event);
    }

    /// Hidden: a picture hides the screen, and the result is said as soon as it is over.
    void observe(const World world, UnitId own, Presentation shown, float seconds, bool hidden = false)
    {
        if (world.mode && modeOf(world).ends == MatchEnd.goals)
            return;                         // a mission has its own words for its end
        recap.watch(world, own);
        if (!recap.isOver)
            return waits(world, own, shown, seconds);
        if (hidden)
        {
            over = says - 0.05f;
            return;
        }
        const before = over;
        over += seconds;
        const view = recap.view(shown.looks);
        if (before < says && over >= says)
            shown.say(view.draw ? "NOBODY WINS" : view.won ? "VICTORY" : "DEFEAT", view.draw ? Mood.draw : view.won ? Mood.won : Mood.lost, null, modeOf(world).yields);        // one sees the other kneel
        if (before < shows && over >= shows)
            shown.hud.showRecap(view);
    }

    /// Where one comes back: what killed them, for as long as they lie there.
    private void waits(const World world, UnitId own, Presentation shown, float seconds)
    {
        if (!world.mode || !modeOf(world).waveMs)
            return;
        if (world.unit(own).alive)
        {
            if (down >= says)
                shown.hud.closeRecap();
            down = -1;
            return;
        }
        if (down < 0)
        {
            down = 0;
            fall = recap.viewOfFall(shown.looks, world.now);        // every blow of this moment has been heard
        }
        const before = down;
        down += seconds;
        if (before < says && down >= says && fall.lines.length)
            shown.hud.showRecap(fall);
    }
}

/// Three, two, one, and then everybody can go. Before the match, or before each round.
struct CountDown
{
    private double counts;          /// since when, on the client's clock. Not a number while nothing counts down
    private uint counted;           /// the last number that was said
    float left = 0;                 /// seconds until it is over, or 0

    /// Says whether it is over now and the fight begins.
    bool show(const ref MatchState match, double nowMs, Presentation shown)
    {
        left = 0;
        if (match.startsInMs && counts != counts)
        {
            counts = nowMs;
            counted = uint.max;
        }
        if (counts != counts)
            return false;
        if (match.phase != MatchPhase.waiting)
        {
            const begins = match.phase == MatchPhase.running;
            if (begins)
                shown.say("FIGHT!", Mood.fight);
            counts = double.nan;
            return begins;
        }
        left = max(1, match.startsInMs - (nowMs - counts)) / 1000;
        const whole = cast(uint) ceil(left);
        if (whole < counted)
            shown.say(text(counted = whole), Mood.count);
        return false;
    }
}
