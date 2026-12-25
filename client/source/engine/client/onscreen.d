/// What the whole screen shows of an open connection: the fight, what every subject beside it adds, and who has a place in it.
module engine.client.onscreen;

import engine.client.camera : FollowCamera;
import engine.client.classchoice : withClasses;
import engine.client.duelbars : tellDuel;
import engine.client.hunted : tellHunted;
import engine.client.online : Online;
import engine.client.play : Play;
import engine.client.view.fighter : bodyFor, Side;
import engine.client.spiritpage : isWornAsSpirit, tellKept;
import engine.uimodel.goods : SocketView;
import engine.uimodel.spirits : CardKind;
import engine.uimodel.views : GoalsView, RatedView, RatingView, ReturnView, ScreenView, SeekView;
import std.algorithm : canFind, max;

package ScreenView screenOf(Online online, Play play)
{
    auto all = play.macroUse.screen((const ref abilities, targets) => play.presentation.models.connected(play.world, play.own, play.targeting.target,
        play.targeting.focus, abilities, play.actions.plates, online.view.names, online.client.world.casts.shown, online.client.nowMs, targets));
    const together = &online.client.together;
    const seeks = &together.seeks;
    all.seek = SeekView(online.social.maySeek, seeks.on, seeks.together, seeks.mode, seeks.size, seeks.rated, seeks.ready, seeks.asked);
    if (all.seek.there)
        foreach (one; together.ratings)
            all.seek.ratings ~= RatingView(one.size, one.rating);
    if (together.isRated)
        all.rated = RatedView(together.rated.size, together.rated.before, together.rated.rating);
    if (online.client.world.returning.mayChange)
        all.talents = withClasses(all.talents, play.presentation.looks, play.world.rules, play.world.unit(play.own));
    all.question = online.social.questionOf(play);
    if (!online.client.world.hasMatch)      // in a match everybody on one's own side has a frame
        all.friends = online.social.partyOf(play);
    all.player.leads = !online.client.world.hasMatch && online.social.leads;
    all.talk = online.social.talkOf(play);
    all.goals = online.worlds.isBare ? GoalsView(isBare: true) : online.errand.goalsOf(play, all.talk.text.length || all.question.words.length);
    all.seek.small = all.goals.title.length > 0;
    all.paper = online.errand.paperOf(play);
    all.goods = online.goods.viewOf(play);
    tellKept(all.spirits, play.world.rules, play.world.unit(play.own), online.client.whole.matches, online.client.whole.missions, online.client.wholeRefusals, online.client.wholeRefusal);
    foreach (ref row; all.talents)
        foreach (ref one; row.options)
            one.closed = isWornAsSpirit(play.world.rules, all.spirits, one.talent);
    foreach (ref card; all.spirits.cards)
        if (card.kind != CardKind.vow && all.spirits.kept[0].canFind(card.talent))
            all.goods.sockets ~= SocketView(card.spell, card.picture);
    tellHunted(all, online.client.world, online.view);
    tellDuel(all, online.client.world, online.view);
    const own = &play.world.unit(play.own);
    all.calm = own.alive && !own.inCombat && !all.duel.there && (online.isStarting || online.social.maySeek && !online.errand.isAway && !online.worlds.isThere);
    if (online.playing && online.client.world.fledAt)
        all.back = ReturnView(true, max(0f, cast(float)(online.client.world.fledAt - online.client.nowMs) / 1000));
    if (online.social.maySeek)
        all.names = online.social.namesOf(play, all.talk.unit);
    all.names ~= online.social.thingsOf(play, all.talk.unit);
    online.deeds.tell(all, play);
    online.levels.tell(all, play);
    return all;
}

/// Somebody came or left, or a match begins. Whoever stays goes on with what they do.
package void arrange(Online online, Play play, const(Side)[] outfits, bool entered, bool again, bool changed)
{
    play.own = online.view.own;
    const(Side)[] sides;
    foreach (ref unit; play.world.units)
        sides ~= bodyFor(outfits, unit.class_, online.client.world.units[online.view.number(unit.id)].looks);
    if (!entered)
    {
        const moves = online.view.moves;
        const selected = play.targeting.target, focus = play.targeting.focus;
        play.targeting.renumber(online.view.persons);
        if (selected && !play.targeting.target)
            play.presentation.hud.targetChanged();
        if (focus && !play.targeting.focus)
            play.presentation.focused();
        play.presentation.arrange(play.own, sides, moves);
        play.shadows.arrange(moves);
        play.signs.arrange(moves);
        play.finish.arrange(moves);
    }
    else
    {
        play.presentation.speaker.hush();
        play.presentation.hud.clearFeedback();
        if (changed)                        // in the next round of a match they are still the same, and otherwise nobody is
            play.targeting.renumber(online.view.persons);
        play.presentation.hud.targetChanged();
        play.presentation.focused();
        play.presentation.begin(play.world, play.own, sides);
        if (!again)
            play.actions.controls.camera = FollowCamera(sides[play.own.value - 1].fighter.eyes, play.world.rules.movement.bodyHeight);
        play.fillBar(sides[play.own.value - 1].bar);
    }
}
