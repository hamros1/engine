/// What the whole screen shows of an open connection: the fight, what every subject beside it adds, and who has a place in it.
module engine.client.onscreen;

import engine.client.camera : FollowCamera;
import engine.client.duelbars : tellDuel;
import engine.client.hunted : tellHunted;
import engine.client.online : Online;
import engine.client.play : Play;
import engine.client.view.fighter : bodyFor, Side;
import engine.client.spiritpage : isWornAsSpirit, tellKept;
import engine.uimodel.goods : SocketView;
import engine.uimodel.spirits : CardKind;
import engine.uimodel.views : ScreenView, SeekView;
import std.algorithm : canFind;

package ScreenView screenOf(Online online, Play play)
{
    auto all = play.macroUse.screen((const ref abilities, targets) => play.presentation.models.connected(play.world, play.own, play.targeting.target,
        play.targeting.focus, abilities, play.actions.plates, online.view.names, online.client.world.casts.shown, online.client.nowMs, targets));
    all.seek = SeekView(online.social.maySeek, online.client.together.seeks.on, online.client.together.seeks.together);
    all.question = online.social.questionOf(play);
    if (!online.client.world.hasMatch)      // in a match everybody on one's own side has a frame
        all.friends = online.social.partyOf(play);
    all.player.leads = !online.client.world.hasMatch && online.social.leads;
    all.talk = online.social.talkOf(play);
    all.goals = online.errand.goalsOf(play);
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
    if (online.social.maySeek)
        all.names = online.social.namesOf(play, all.talk.unit);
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
        play.targeting.renumber(moves);
        if (selected && !play.targeting.target)
            play.presentation.hud.targetChanged();
        if (focus && !play.targeting.focus)
            play.presentation.focused();
        play.presentation.arrange(play.own, sides, moves);
    }
    else
    {
        play.presentation.speaker.hush();
        play.presentation.hud.clearFeedback();
        if (changed)                        // in the next round of a match they are still the same, and otherwise nobody is
        {
            const moves = online.view.moves;
            play.targeting.renumber(moves);
        }
        play.presentation.hud.targetChanged();
        play.presentation.focused();
        play.presentation.begin(play.world, play.own, sides);
        if (!again)
            play.actions.controls.camera = FollowCamera(sides[play.own.value - 1].fighter.eyes, play.world.rules.movement.bodyHeight);
        play.fillBar(sides[play.own.value - 1].bar);
    }
}
