/// What the player's commands become on their way to the server, and what its answers mean for what was shown at once.
module engine.client.commands;

import engine.client.online : Online;
import engine.client.play : Notice, Play;
import engine.client.predict.feedback : Feedback;
import engine.client.predict.snapshots : inputOf;
import engine.client.wearing : wearElsewhere, wearWith;
import engine.game.defs : SpellId;
import engine.game.events : CastFailed, GameEvent;
import engine.game.rules : isSteered;
import engine.game.dashes : mayStepBehind;
import engine.game.step : ChooseClass, ChooseTalent, ChooseWhole, StartAttack, StopAttack, StopCasting, UseSpell;
import engine.game.travel : airborneOf, displace, wayOf;
import engine.game.unit : UnitId;
import held = engine.protocol.holding;
import wire = engine.protocol.messages;
import std.sumtype : match;

package final class Commands
{
    private Online online;
    private Feedback feedback;
    uint lastSample;                /// of the player's movement on the ground, zero in the air

    this(Online online)
    {
        this.online = online;
    }

    /// Another place, or the next round.
    void restart()
    {
        feedback = Feedback.init;
        lastSample = 0;
    }

    /// How many motions were shown that the server has not spoken about yet.
    size_t unconfirmed() const
    {
        return feedback.unconfirmed;
    }

    /// A target choice precedes the commands that depend on it, on this same press.
    void give(Play play)
    {
        bool selected;
        auto commands = play.take(selected);
        if (!online.playing)                    // the server hears talents before a round, or they wait until it does. Nothing else is kept
        {
            foreach (ref command; commands)
                command.action.match!((const ChooseTalent choice) {
                    if (online.isStarting && online.client.world.match.round)
                        online.send(wire.ChooseTalent(choice.talent.value));
                    else
                        play.give(choice);
                }, (const ChooseClass choice) {
                    if (online.isStarting && online.client.world.match.round)
                        online.send(held.ChooseClass(choice.class_.value));
                }, (const ChooseWhole choice) => play.give(choice), (const _) {});
            return;
        }
        online.social.seek(play);
        online.social.speak(play, play.wantsTalk);
        play.wantsTalk = UnitId.init;
        if (play.wantsThing)
            online.using.use(play, play.wantsThing);
        play.wantsThing = 0;
        foreach (choice; play.elsewhere)
            wearElsewhere(online, play.world, choice);
        play.elsewhere = null;
        if (selected)
            online.send(wire.SetTarget(online.view.number(play.targeting.target)));
        foreach (ref command; commands)
            command.action.match!(
                (const StartAttack action) => attack(action.target),
                (const StopAttack _) => attack(UnitId.init),
                (const StopCasting _) {
                    foreach (request; online.client.world.casts.cancellations())
                        online.send(wire.StopCasting(request));
                },
                (const UseSpell action) => use(play, action),
                (const ChooseTalent choice) => online.send(wire.ChooseTalent(choice.talent.value)),
                (const ChooseClass choice) => online.send(held.ChooseClass(choice.class_.value)),
                (const ChooseWhole choice) => wearWith(online, play.world, choice.all),
                (const _) { assert(0); },
            );
    }

    private void attack(UnitId target)
    {
        online.view.attack(target);
        online.send(wire.SetAttack(online.view.number(target)));
    }

    private void use(Play play, const UseSpell action)
    {
        const spell = action.spell;
        wire.CastSpell message;
        bool predict;
        const winding = online.client.world.casts.shown.spell;      // on the screen, so this press can be a second thought about it
        const reason = feedback.press(online.client, play.world, play.own, spell, action.target,
            online.view.number(action.target), message, predict, play.actions.controls.pendingJump,
            play.actions.controls.pendingRelease,
            play.actions.controls.pendingRelease || play.actions.controls.sampledStop ? lastSample : 0, action.travelInput);
        if (reason)
        {
            const failed = GameEvent(CastFailed(play.own, spell, reason));
            play.presentation.failed(failed);
            play.describe(failed);
            return;
        }
        const way = wayOf(play.world, play.world.unit(play.own), spell, action.target, action.travelInput);
        if (isSteered(way) || mayStepBehind(play.world, play.world.unit(play.own), spell))
            message.travelInput = [inputOf(action.travelInput.buttons, action.travelInput.facing)];
        message.again = action.again && winding == spell;
        online.send(message);
        if (predict)
            if (way)
            {
                auto caster = &play.world.unit(play.own);
                if (displace(play.world, caster.body_, *way, action.target, message.request, action.travelInput))
                    online.client.world.own.submit(caster.body_.travel, airborneOf(*way));
            }
        if (predict)
            followCast(play);           // a cast that it breaks is lowered before its own motion begins
        if (play.presentation.press(spell, action.target, predict ? message.request : 0))
            feedback.shown(message.request, spell);
        followCast(play);
        play.notices ~= Notice(message);
    }

    /// The bar, pose and loop all follow the same prediction.
    private void followCast(Play play)
    {
        const bar = online.client.world.casts.shown;
        const spell = bar.spell;
        play.presentation.visuals.predict(spell, cast(float) bar.filled(online.client.nowMs));
        SpellId stopped;
        if (!feedback.followCast(spell, stopped))
            return;
        play.presentation.followCast(stopped, spell);
    }

    /// The answers to casts, before the events that follow from them are shown.
    void answered(Play play)
    {
        foreach (ref answer; online.client.world.answers)
        {
            play.notices ~= Notice(answer);
            const accepted = answer.result == wire.CastResult.done;
            if (!feedback.wasWrong(answer.request, SpellId(answer.spell), accepted))
                continue;
            play.presentation.refused(answer.request);
            // It is another spell there, and that one carries nobody.
            if (accepted && !play.world.rules.displacement(SpellId(answer.spell)))
                online.client.world.own.refused(answer.request);
        }
        foreach (request, spell; online.client.world.corrected)
            if (feedback.wasWrong(request, spell, false))
                play.presentation.refused(request);
    }

    /// The events of this step.
    void heard(Play play)
    {
        foreach (i, ref event; play.world.events)
        {
            const request = online.view.launchRequests.get(i, 0);
            play.presentation.heard(event, feedback.predicted(play.own, event, request), request);
            play.describe(event);
        }
        followCast(play);
    }
}
