/// What to show for a local cast while the server's answers and events arrive.
module engine.client.predict.feedback;

import engine.client.predict.casting : MidCast;
import engine.client.state : ClientState, Picture;
import engine.client.view.track : Track;
import engine.game.cast_ : mustStand, mayQueue, needsMovementDecision, timesOf, whyNot;
import engine.game.control : MoveInput, travels;
import engine.game.defs : AuraKind, CastBreak, DisplaceDirection, SpellFlag, SpellId;
import engine.game.events;
import engine.game.forms : baseOf, Form, othersOf;
import engine.game.habits : feintOf;
import engine.game.midcast : goesOn;
import engine.game.movement : canLand;
import engine.game.space : faces, inRange;
import engine.game.unit : Medium, powerUnit, Stored, Unit, UnitId;
import engine.game.world : World;
import wire = engine.protocol.messages;
import std.algorithm : any;
import std.sumtype : match;

struct Feedback
{
    private SpellId aiming;
    private SpellId[uint] instant;       /// motions still awaiting a launch, by request

    private static bool spatial(CastFailure reason) pure @safe
    {
        return reason == CastFailure.cannotSee || reason == CastFailure.outOfRange ||
            reason == CastFailure.cannotMove || reason == CastFailure.notFacing || reason == CastFailure.notInSight || reason == CastFailure.moving;
    }

    // whyNot already checked this enemy at the interpolated position. The
    // latest report can contradict that facing test without predicting a hit.
    private static bool facingDisputed(const ref Picture picture, World world, const ref Unit caster,
        SpellId spell, UnitId target, ushort number)
    {
        const seen = number in picture.units;
        if (!seen || number == picture.area.you || !seen.vitals.health || !seen.flags.has(wire.MoverFlag.alive) ||
            !seen.pose.travelling || seen.pose.at.number < picture.lastSnapshot ||
            seen.pose.at.number <= world.now.number - Track.delay)
            return false;
        auto enemy = world.unit(target);
        enemy.body_.position = seen.pose.position;
        return faces(caster, enemy, world.rules.combat.castArc) &&
            inRange(world, caster, enemy, world.rules.spell(spell));
    }

    /// The displayed target can be inside the minimum after the server
    /// has already pushed it away. Never place it at a guessed endpoint.
    private static bool rangeDisputed(const ref Picture picture, World world, const ref Unit caster,
        SpellId spell, UnitId target, ushort number)
    {
        const row = world.rules.spell(spell);
        if (!row.flags.has(SpellFlag.centreRange))
            return false;
        const seen = number in picture.units;
        if (!seen || number == picture.area.you || !seen.vitals.health || !seen.flags.has(wire.MoverFlag.alive) ||
            seen.pose.at.number < picture.lastSnapshot || seen.pose.at.number <= world.now.number - Track.delay)
            return false;
        if (seen.pose.travelling)
            return true;
        if (!seen.track.shown(world.now.number).travelling)
            return false;
        auto enemy = world.unit(target);
        enemy.body_.position = seen.pose.position;
        return inRange(world, caster, enemy, row);
    }

    CastFailure press(ref ClientState client, World world, UnitId own, SpellId spell, UnitId target,
        ushort number, out wire.CastSpell message, out bool predictInstant, bool pendingJump = false,
        bool pendingRelease = false, uint stopInput = 0,
        MoveInput travelInput = MoveInput.init)
    {
        auto caster = world.unit(own);
        const keeps = world.rules.spell(spell).flags.has(SpellFlag.keepsCast) ? MidCast.keeps : MidCast.ordinary;
        pendingJump |= caster.body_.remembers > 0;
        if (caster.isCasting && client.world.casts.isStopping)
        {
            import engine.game.unit : Cast;

            if (world.rules.spell(caster.cast_.spell).globalCooldownMs)
                caster.globalCooldownEnds = world.now;
            caster.cast_ = Cast.init;                   // as the server's stopCast does
        }
        if (onlyTheServerKnows(client, world, own, spell))
        {
            message = client.press(spell, number, 0, 0, true, keeps);
            client.world.casts.submitted(message.request);
            return CastFailure.none;
        }
        const reason = whyNot(world, caster, spell, target, false, false, travelInput);
        import engine.game.travel : wayOf;
        const displacement = wayOf(world, caster, spell, target, travelInput);
        if (displacement && displacement.direction == DisplaceDirection.fromInput && !travels(travelInput.buttons))
            return reason;
        // The target of combo points is not on the wire. Let the server check it.
        const unknownTarget = reason == CastFailure.needsComboPoints && caster.comboPoints;
        bool queued = mayQueue(world, caster, spell, reason);
        const owner = client.world.own;
        const disputed = owner && (owner.movementUncertain ||
            ((!reason || reason == CastFailure.outOfRange) && world.rules.needsTarget(spell) && owner.awaitingTravel) ||
            (reason == CastFailure.outOfRange && rangeDisputed(client.world, world, caster, spell, target, number)) ||
            (reason == CastFailure.cannotMove && owner.provisionalFlight) ||
            (reason == CastFailure.notFacing && facingDisputed(client.world, world, caster, spell, target, number)));
        // A wind-up may reach the server on landing or takeoff. An otherwise
        // queueable global cooldown can also end by this input (see below).
        const boundary = (pendingRelease && !pendingJump && caster.body_.medium == Medium.ground &&
                reason == CastFailure.moving) ||
            (needsMovementDecision(world, caster, spell, queued ? CastFailure.none : reason, pendingJump) &&
                (caster.body_.medium != Medium.air || canLand(world.map, world.rules.movement, caster.body_)));
        // An earlier press has no answer yet, and may have spent the power. Then the button may be another spell on the server, one that can be used.
        const power = world.rules.class_(caster.class_).power;
        bool fitsAs(Form form)
        {
            if (form.from > caster.powers[power].whole)
                return false;       // spending never leads there
            auto trial = caster;
            trial.powers[power].parts = form.from * powerUnit;
            if (form.whenEmpty)
            {
                const button = world.rules.spell(baseOf(world.rules.spell(form.spell)));
                trial.powers[button.power].parts = 0;
                trial.uses = caster.uses.dup;
                trial.uses[button.id] = Stored.init;
            }
            return whyNot(world, trial, form.spell, target, false, false, travelInput) == CastFailure.none;
        }
        if (reason && !unknownTarget && !queued && !boundary && client.world.casts.isAsking && othersOf(world, caster, spell).any!fitsAs)
        {
            message = client.press(spell, number, 0, 0, true, keeps);
            client.world.casts.submitted(message.request);
            return CastFailure.none;
        }
        // Preserve the first failure. Only the server can decide what comes after
        // a disputed spatial test (including missing power or combo points).
        if (reason && !unknownTarget && !queued && !boundary && !(disputed && spatial(reason)))
            return reason;
        // The sample identifies a single transition. It grants no local permission.
        uint stop;
        if (stopInput && !pendingJump && caster.body_.medium == Medium.ground &&
            (pendingRelease ? reason == CastFailure.moving : reason == CastFailure.none))
        {
            const row = world.rules.spell(spell);
            if (mustStand(world, caster, row))
                stop = stopInput;
        }
        if (disputed || boundary)
        {
            const row = world.rules.spell(spell);
            if (displacement || world.rules.needsTarget(spell) ||
                mustStand(world, caster, row))
            {
                message = client.press(spell, number, 0, 0, true, keeps);
                message.stopInput = stop;
                client.world.casts.submitted(message.request);
                return CastFailure.none;
            }
        }
        // A wind-up can become instant. Predict which pose to start when the global
        // cooldown ends by this input, one step per input since the last snapshot.
        // Ordinary instant attacks keep their existing queue and strike timing.
        if (reason == CastFailure.globalCooldown && world.rules.spell(spell).castMs && client.world.own &&
            caster.globalCooldownEnds.number <= client.world.reported.at.number
                + client.world.own.state.lastInput - client.world.reported.lastInput)
        {
            caster.globalCooldownEnds = world.now;
            queued = whyNot(world, caster, spell, target, false) != CastFailure.none;
        }
        const times = timesOf(world, caster, world.rules.spell(spell));
        // The first bar can already be running while the server's reply is in flight.
        const waitForStart = queued || client.world.casts.shown.spell && !keeps;
        const breaks = keeps && !queued && caster.isCasting && !goesOn(world, caster);
        message = client.press(spell, number, times.castMs, times.globalMs, waitForStart, breaks ? MidCast.breaks : keeps);
        message.stopInput = stop;
        predictInstant = !times.castMs && !waitForStart;
        return CastFailure.none;
    }

    /// Two presses that nothing is shown for before the answer. One lets go of a cast that is held, or makes it a feint. The other is on a button with
    /// several forms while a change of shape is still under way: it will be another spell there.
    private bool onlyTheServerKnows(const ref ClientState client, const World world, UnitId own, SpellId spell) const
    {
        const base = baseOf(world.rules.spell(spell));
        const winding = client.world.casts.shown.spell;
        if (winding && (world.rules.spell(winding).holdMs || feintOf(world.rules, world.unit(own), world.rules.spell(winding))) && baseOf(world.rules.spell(winding)) == base)
            return true;
        return instant.byValue.any!(pressed => world.rules.effectsOf(pressed).any!(effect => effect.aura == AuraKind.shape))
            && world.rules.tables.spells.any!(row => row.formOf == base);
    }

    void shown(uint request, SpellId spell)
    {
        instant[request] = spell;
    }

    /// How many motions still wait for their launch or for a refusal.
    size_t unconfirmed() const { return instant.length; }

    /// Confirm only a motion that actually began on this request.
    bool take(uint request, SpellId spell)
    {
        return request && instant.get(request, SpellId.init) == spell && instant.remove(request);
    }

    /// The answer to a motion that began on this request. Is it to be taken back? The button can have been another spell on the server.
    bool wasWrong(uint request, SpellId spell, bool accepted)
    {
        const played = instant.get(request, SpellId.init);
        return played && !(accepted && played == spell) && instant.remove(request);
    }

    bool predicted(UnitId own, const ref GameEvent event, uint request)
    {
        bool played;
        event.match!(
            (const CastLaunched done) {
                if (done.caster == own)
                {
                    if (aiming == done.spell)
                        aiming = SpellId.init;
                    played = take(request, done.spell);
                }
            },
            (const CastStopped stop) { if (stop.caster == own) aiming = SpellId.init; },
            (const _) {},
        );
        return played;
    }

    bool followCast(SpellId spell, out SpellId ended)
    {
        if (aiming == spell)
            return false;
        ended = aiming;
        aiming = spell;
        return true;
    }
}
