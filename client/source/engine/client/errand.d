/// Missions on the player's side: what the screen says of them, and what the player answers.
module engine.client.errand;

import engine.client.banner : Mood;
import engine.client.online : Online;
import engine.client.footways : Footways;
import engine.client.goalguide : Guidance, guidanceOut, guidanceTo, Patience;
import engine.client.play : Play;
import engine.client.questionstrip : QuestionStrip;
import engine.game.people : mayTalk;
import engine.game.unit : UnitId;
import engine.game.talks : MissionId;
import engine.protocol.world : BookRow, ChooseOption, MarkKind;
import engine.protocol.deeds : ChooseForm;
import engine.protocol.errands : ChoosePlace, LeaveArea, MissionLoss, MissionOutcome, MissionState;
import engine.protocol.messages : UnitKind;
import engine.uimodel.views : GoalLine, GoalsView, PaperPlace, PaperView, PaperWay;
import std.algorithm : any, canFind, min;
import std.conv : text, to;

package final class Errand
{
    private Online online;
    private bool asksHome;                  /// whether they are sure that they leave the mission
    private uint before;                    /// the latest question of others at that time
    private uint said;                      /// the number of the area whose end was told
    private ushort host;                    /// whom the player answered last, as the server numbers them, or 0
    private uint came;                      /// the number of the area where they are
    private double cameAt = 0;              /// since then, in the time of the server
    private uint lost;                      /// the mission that was lost where they were last, or 0
    private Patience patience;
    private Footways ways;                  /// in the village

    this(Online online)
    {
        this.online = online;
    }

    private ref const(MissionState) state() const
    {
        return online.client.world.mission;
    }

    /// On a mission, also once it is decided.
    bool isAway() const { return state.mission != 0; }

    /// Whether that is asked now: before others that already waited, but not before a match that is ready, or what somebody asks later. Those can run out.
    bool isLeaving() const { return asksHome && isAway && online.client.together.latest <= before && !online.client.together.hasMatch; }

    /// Tells what is new, and sends what the player has chosen.
    void follow(Play play)
    {
        auto hud = play.presentation.hud;
        if (state.mission && state.outcome == MissionOutcome.open)
            lost = 0;
        const area = online.client.world.area.matchId;
        if (state.mission && state.outcome != MissionOutcome.open && said != area && !play.finish.comes)
        {
            said = area;
            const won = state.outcome == MissionOutcome.won, home = state.outcome == MissionOutcome.home;
            lost = won || home ? 0 : state.mission;
            play.presentation.say(won ? "MISSION DONE" : home ? "HOME AGAIN" : "MISSION FAILED", won ? Mood.won : home ? Mood.draw : Mood.lost, whyLost(play));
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
        if (hud.talk.answered && hud.talk.answered <= talk.options.length)
        {
            const option = talk.options[hud.talk.answered - 1];
            online.send(ChooseOption(talk.unit, talk.talk, option));
            hud.open(play.presentation.looks.errands.doing(option));
            host = talk.unit;
        }
        if (host && !isNear(play, host))
        {
            hud.farewell();
            host = 0;
        }
        const speaks = host ? online.view.local(host) : UnitId.init;
        hud.windows.forge.smith = speaks.value;
        if (speaks)
            hud.windows.forge.smithAt = play.world.unit(speaks).body_.position;
        hud.talk.answered = 0;
        hud.menu.mayGoHome = state.mission && state.outcome == MissionOutcome.open;
        auto question = &hud.windows.question;
        if (!hud.menu.mayGoHome)
            asksHome = false;
        else if (question.chosen)
        {
            if (asksHome && question.chosen == QuestionStrip.Chosen.leave)
                online.send(LeaveArea(area));
            asksHome = false;
        }
        else if (hud.menu.goesHome)
        {
            asksHome = true;
            before = online.client.together.latest;
        }
        if (hud.menu.mayGoHome)
            hud.menu.goesHome = false;
        question.chosen = QuestionStrip.Chosen.nothing;
    }

    /// As near as to speak to them.
    private bool isNear(Play play, ushort unit) const
    {
        const who = online.view.local(unit);
        return who && mayTalk(play.world, play.world.unit(play.own), play.world.unit(who));
    }

    private string whyLost(Play play) const
    {
        final switch (state.why)
        {
        case MissionLoss.none: return null;
        case MissionLoss.goal: return play.presentation.looks.errands.lost(state.broken);
        case MissionLoss.fallen: return "Nobody was left standing";
        case MissionLoss.time: return "The time was up";
        }
    }

    /// On a mission what is to be done there. In the village what they have said yes to, and where it begins.
    /// Speaks: a window with what somebody says or asks is open.
    GoalsView goalsOf(Play play, bool speaks)
    {
        enum double settles = 3000;         // ms after somebody came until what they read is new. Ours
        const now = online.client.nowMs, area = online.client.world.area.matchId;
        if (area != came)
        {
            came = area;
            cameAt = now;
        }
        auto view = linesOf(play);
        if (lost && !isAway && !online.arriving)
            view.beaten = play.presentation.looks.errands.mission(lost).beaten;
        const out_ = isAway ? Guidance.init : guidanceOut(play, ways, now);     // a part of the search in every picture, once a mission is taken
        if (!view.title.length)
        {
            patience.watch(0, 0, true, now);        // in a match and before the first mission nobody waits for them
            return view;
        }
        const isOpen = state.outcome == MissionOutcome.open, own = &play.world.unit(play.own);
        view.fights = own.inCombat;
        view.waits = speaks || view.fights || !own.alive || !isOpen || isSpokenTo(play);
        view.isOld = !isAway && now - cameAt < settles;
        const guidance = !isOpen || online.client.world.hasMatch && !isAway ? Guidance.init : isAway ? guidanceTo(online, play, state.goals) : out_;
        view.mark = guidance.mark;
        uint done;
        foreach (goal; state.goals)
            done += goal.have;
        patience.watch((cast(ulong) area << 32) + (state.stage << 8) + done, guidance.left, view.waits || !view.next.length || !isAway && !view.mark.there, now);
        view.stuck = patience.stuck;
        return view;
    }

    /// Everybody whom a computer plays there belongs to the mission. In the village only whoever gave one that they have said yes to.
    private bool isSpokenTo(Play play) const
    {
        const rows = &play.presentation.looks.errands;
        foreach (id, ref unit; online.client.world.units)
            if (unit.kind == UnitKind.creature && play.presentation.hud.windows.bubbles.over(online.view.local(id).value).length &&
                (isAway || online.client.book.any!((ref const one) => one.taken && rows.askerOf(MissionId(one.mission)) == unit.name)))
                return true;
        return false;
    }

    private GoalsView linesOf(Play play) const
    {
        const rows = &play.presentation.looks.errands;
        if (!state.mission)
        {
            enum size_t most = 3;           // ours
            GoalsView waits;
            string[] places;
            foreach (ref one; online.client.book)
                if (one.taken && (waits.title.length ? 1 : 0) + waits.lines.length < most && !online.client.world.hasMatch)
                {
                    const row = &rows.mission(one.mission);
                    if (waits.title.length)
                        waits.lines ~= GoalLine(row.title, false, true);
                    else
                        waits.title = row.title;
                    if (!places.canFind(row.begins))
                        places ~= row.begins;
                }
            foreach (place; places[0 .. min($, 2)])     // under the names: what to do for them
                waits.lines ~= GoalLine(place);
            return waits;
        }
        GoalsView view = {title: rows.mission(state.mission).title, rank: rows.rankOf(state.stage), stage: state.stage};
        foreach (goal; state.goals)
            view.lines ~= GoalLine(goal.need > 1 ? text(rows.goal(goal.goal), " ", goal.have, "/", goal.need) : rows.goal(goal.goal), goal.have >= goal.need, rows.holds(goal.goal));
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
