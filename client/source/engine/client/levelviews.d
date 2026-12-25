/// What the server has said about experience, and what the screen says of it: the bar in the window of the character at any time, and what a match or a mission gave only
/// when the player is back from there, where nobody fights and nothing else is said of the end. Nor while they look on at a duel.
module engine.client.levelviews;

import engine.client.levelrows;
import engine.client.online : Online;
import engine.client.play : Play;
import engine.protocol : ExperienceGained, Progress;
import engine.uimodel.views : AdvanceView, ScreenView;

/// To this player alone, wherever they are.
struct LevelNews
{
    Progress own;
    ExperienceGained[] gained;              /// since somebody last looked, the oldest first
}

package ExperienceGained copyOf(const ExperienceGained told)
{
    return ExperienceGained(told.class_, told.isWon, told.experience, told.less, told.more.dup, told.before, told.now);
}

package final class LevelTeller
{
    private Online online;
    private AdvanceView last;

    this(Online online) { this.online = online; }

    void tell(ref ScreenView all, Play play)
    {
        const rows = play.presentation.looks.levels;
        auto news = &online.client.levels;
        all.level = viewOf(rows, news.own);
        if (news.gained.length)
        {
            last = viewOf(rows, news.gained[0], last.number + 1);
            news.gained = news.gained[1 .. $];
        }
        all.advance = last;
        all.advance.waits = play.world.mode || online.client.world.hasMatch || all.duel.there || play.world.unit(play.own).inCombat || play.finish.comes || online.arriving;
    }
}
