/// Missions on the player's side: what the screen says of them, and what the player answers.
module engine.client.errand;

import engine.client.banner : Mood;
import engine.client.online : Online;
import engine.client.play : Play;
import engine.protocol.deeds : ChooseForm;
import engine.protocol.errands : AnswerTalk, ChoosePlace, LeaveArea, MissionOutcome, MissionState;
import engine.uimodel.views : GoalLine, GoalsView, PaperPlace, PaperView, PaperWay;
import std.conv : text, to;

package final class Errand
{
    private Online online;
    private uint said;                      /// the number of the area whose end was told

    this(Online online)
    {
        this.online = online;
    }

    private ref const(MissionState) state() const
    {
        return online.client.world.mission;
    }

    /// Tells what is new, and sends what the player has chosen.
    void follow(Play play)
    {
        auto hud = play.presentation.hud;
        const area = online.client.world.area.matchId;
        if (state.mission && state.outcome != MissionOutcome.open && said != area && !play.finish.comes)
        {
            said = area;
            const won = state.outcome == MissionOutcome.won, home = state.outcome == MissionOutcome.home;
            play.presentation.say(won ? "MISSION DONE" : home ? "HOME AGAIN" : "MISSION FAILED", won ? Mood.won : home ? Mood.draw : Mood.lost);
        }
        foreach (ref one; online.client.rewards)
            if (one.look)
                hud.windows.chat.note(play.presentation.looks.errands.mission(one.mission).prize);
        online.client.rewards = null;

        if (const mission = hud.windows.paper.chosen)
        {
            if (hud.windows.paper.form > 1)         // the first is what one gets without choosing
                online.send(ChooseForm(mission, hud.windows.paper.form));
            else
                online.send(ChoosePlace(mission));
        }
        hud.windows.paper.chosen = 0;
        const talk = &online.client.world.talk;
        if (hud.talk.answered && talk.offers)
            online.send(AnswerTalk(talk.unit, talk.talk, hud.talk.answered == 1));
        hud.talk.answered = 0;
        hud.menu.mayGoHome = state.mission && state.outcome == MissionOutcome.open;
        if (hud.menu.goesHome && hud.menu.mayGoHome)
            online.send(LeaveArea(area));
        hud.menu.goesHome = false;
    }

    GoalsView goalsOf(Play play) const
    {
        if (!state.mission)
            return GoalsView.init;
        const rows = &play.presentation.looks.errands;
        GoalsView view = {title: rows.mission(state.mission).title, rank: rows.rankOf(state.stage)};
        foreach (goal; state.goals)
            view.lines ~= GoalLine(goal.need > 1 ? text(rows.goal(goal.goal), " ", goal.have, "/", goal.need) : rows.goal(goal.goal), goal.have >= goal.need);
        return view;
    }

    PaperView paperOf(Play play) const
    {
        const world = &online.client.world;
        if (!world.places.length)
            return PaperView.init;
        PaperView view = {told: world.placesTold};
        foreach (ref row; play.presentation.looks.errands.places)
        {
            PaperPlace place = {title: row.title, road: row.road, at: [row.place.x, row.place.y], mark: row.mark, mission: row.mission.value, asks: play.presentation.looks.errands.askerOf(row.mission)};
            bool leads = !row.mission;
            foreach (one; world.places)
                if (row.mission && one.mission == row.mission.value)
                {
                    leads = true;
                    place.way = one.state.to!string.to!PaperWay;
                }
            if (leads)
                view.places ~= place;
        }
        return view;
    }
}
