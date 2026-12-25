/// What the loader cannot see in the tables, because each row alone is fine.
module engine.game.rulecheck;

import engine.game.defs;
import engine.game.forms : baseOf;
import engine.game.helpless : isHelpless;
import engine.game.modifiers : shareTag;
import engine.game.objectivecheck : checkObjectives;
import engine.game.past : longestPastMs;
import engine.game.rules : isSteered, Rules, RulesException;
import std.algorithm : all, any, canFind, count;
import std.conv : text;

@safe:

/// Whether something answers to one of its tags, and so could go on from it: a proc, an aura that gathers, or a place that echoes or is lit.
/// A tag that only modifiers name sets nothing off.
private bool isAnswered(const Rules rules, SpellId id)
{
    const tags = rules.spell(id).tags;
    return rules.tables.procs.any!((ref const row) => shareTag(row.tags, tags))
        || rules.tables.effects.any!((ref const row) => row.aura == AuraKind.gathers && shareTag(row.affects, tags))
        || rules.tables.zones.any!((ref const row) => shareTag(row.echoes, tags) || shareTag(row.litBy, tags));
}

package void check(const Rules rules)
{
    import engine.game.habits : isRight, needsButtons;
    checkForms(rules);
    checkZones(rules);
    checkObjectives(rules);
    import engine.game.brim : checkLearning;
    checkLearning(rules);
    void require(bool condition, lazy string message)
    {
        if (!condition)
            throw new RulesException(message);
    }

    with (rules)
    {
        import engine.game.powers : stages;
        foreach (ref row; tables.matchModes)
            require(!row.roundsToWin ? !row.breakMs && !row.pauseMs : row.ends != MatchEnd.goals && row.breakMs && row.breakMs <= ushort.max,
                text("match mode ", row.id.value, ": rounds need a side that wins them, and a break before each, no longer than 65 s"));
        foreach (ref row; tables.matchModes)
            require(!row.yields || row.ends == MatchEnd.lastSide, text("match mode ", row.id.value, ": whoever yields is out, so the last side has to win"));
        foreach (ref row; tables.matchBorders)
            require(row.returnYards > 0 && row.returnYards < row.leaveYards && row.awayMs && row.awayMs <= ushort.max && tables.matchModes.any!((ref const mode) => mode.id == row.mode && mode.yields),
                text("match border ", row.id, ": one leaves it farther out than one comes back, has a time for it, and then yields"));
        foreach (ref row; tables.talentRows)
            require(row.moment == ChoiceMoment.once || !row.opensMs && tables.talents.all!((ref const talent) => talent.row != row.id || isPassive(talent.spell)
                || tables.spirits.canFind!(spirit => spirit.talent == talent.id)),
                text("talent row ", row.id.value, ": what is chosen in calm does not open later and is a passive"));
        foreach (i, ref row; tables.powerGains)
        {
            const def = powers[row.power];
            require(secondary(row.class_) == &tables.powerGains[i] && row.power != class_(row.class_).power &&
                def.maximum && def.maximum <= ubyte.max && (def.pointMs || def.maximum % stages == 0) && row.atStart <= def.maximum &&
                !def.perSecond && !def.spiritFactor && !(def.pointMs && powers[class_(row.class_).power].pointMs),
                text("invalid secondary power for class ", row.class_.value));
        }
        foreach (ref row; tables.powers)
            require(!row.pointMs || row.maximum && !row.perSecond && !row.spiritFactor,
                text("powers: ", row.power, " comes back in points or by the second, not both"));
        foreach (ref row; tables.powerSteps)
            require(row.from && row.from <= powers[row.power].maximum && !isHarmful(row.spell) && !isPassive(row.spell)
                && (!row.class_ || class_(row.class_).power == row.power) && !(row.fromWounds && row.empties)
                && (row.empties || !rules.spell(row.spell).durationMs || procsOf(row.spell).canFind!(p => p.on.has(ProcOn.expired))), text("power_steps: spell ", row.spell.value, " needs an amount that can be reached and an aura of its own unit"));
        foreach (ref row; tables.resonances)
            require(row.first != row.second && isPassive(row.spell) == (row.moment == Moment.none) && !displacement(row.spell) && !rules.spell(row.spell).tags.length, text("resonances: spell ", row.spell.value, " is a passive, or something that a moment sets off"));
        foreach (ref row; tables.paths)
        {
            const path = displacement(row.spell);
            require(path && path.direction == DisplaceDirection.throughTarget && row.width > 0 && isHarmful(row.hits)
                && !isHarmful(row.braked) && !isHarmful(row.wall) && !displacement(row.hits) && !forcesTarget(row.hits),
                text("spell_paths of spell ", row.spell.value, " needs a path through a target, a width, a hit and two effects on the caster"));
        }
        foreach (ref row; tables.statConversions)
            require(layerOf(row.from) < layerOf(row.to),
                text("stat_conversions: ", row.from, " cannot lead to ", row.to, ", which is not in a later layer"));
        require(!combat.movedSpell || rules.spell(combat.movedSpell).durationMs && effectsOf(combat.movedSpell).all!(e => e.aura == AuraKind.firm && e.targets.shape == Shape.caster), "combat_rules: movedSpell only keeps its unit where it is, for a while");
        foreach (ref spell; tables.spells)
        {
            require(!spell.marks && !spell.gainsPerMark && !spell.flags.has(SpellFlag.keepsMarks) || spell.marks && needsTarget(spell.id) && !spell.flags.has(SpellFlag.finisher) && (!spell.projectileSpeed || spell.huntsMs) && !spell.holdMs,
                text("spell ", spell.id.value, " can only use up marks at its launch, on a target, without a missile"));
            require(!spell.huntsMs || spell.projectileSpeed > 0 && !spell.missiles && needsTarget(spell.id), text("spell ", spell.id.value, " hunts one target, and needs a speed"));
            require(spell.minRange >= 0 && spell.minRange <= spell.range &&
                (!spell.minRange || spell.flags.has(SpellFlag.centreRange)) &&
                !(spell.flags.has(SpellFlag.centreRange) && spell.flags.has(SpellFlag.meleeRange)),
                text("spell ", spell.id.value, " has an invalid range"));
            require(!spell.flags.has(SpellFlag.usesAllPower) || (spell.cost > 0) != (spell.countsAtLeast > 0),
                text("spell ", spell.id.value, " uses all power and needs a least cost, or counts as a least amount"));
            require(!spell.countsAtLeast || spell.flags.has(SpellFlag.usesAllPower) && zonesOf(spell.id).canFind!(z => z.endSpell && rules.spell(z.endSpell).power == spell.power),
                text("spell ", spell.id.value, " counts points only for a place that goes off"));
            require(!spell.gains || !spell.cost && powers[spell.power].startsEmpty && spell.gains <= powers[spell.power].maximum,
                text("spell ", spell.id.value, " can only add to a power that starts empty, and not cost it too"));
            require(!spell.openFactor || combat.earnedCritFactor && spell.openFactor >= 1, text("spell ", spell.id.value, ": openFactor is for critical hits that are earned, and never makes them weaker"));
            require(!spell.feintMs || spell.castMs && !spell.holdMs && spell.feintMs < spell.cooldownMs, text("spell ", spell.id.value, " needs a cast to feint in, and a feint costs less time"));
            require(!spell.holdMs || spell.castMs, text("spell ", spell.id.value, " needs a wind-up before it can be held"));
            require(!spell.flags.has(SpellFlag.tooEarly) || spell.formOf && !isHarmful(spell.id), text("spell ", spell.id.value, " is no form of a button, or does something"));
            require(!spell.flags.has(SpellFlag.throughWalls) || needsTarget(spell.id) && !spell.projectileSpeed, text("spell ", spell.id.value, " looks for no target, or has a missile that a wall would stop"));
            require(!spell.flags.has(SpellFlag.ownCooldown) || spell.formOf, text("spell ", spell.id.value, " has no button to differ from"));
            require(!spell.flags.has(SpellFlag.leavesCost) || spell.cost && effectsOf(spell.id).canFind!(e => e.aura == AuraKind.burns && e.power == spell.power),
                text("spell ", spell.id.value, " leaves its cost for an aura that burns it"));
            require(!spell.flags.has(SpellFlag.keepsCast) || !spell.castMs && !spell.globalCooldownMs, text("spell ", spell.id.value, " is used during a cast, so it has none and no global cooldown"));
            require(!spell.leapsFrom || spell.flags.has(SpellFlag.meleeRange) && !spell.castMs && !displacement(spell.id), text("spell ", spell.id.value, " can only leap to a neighbour, at once"));
            require(spell.movingShare >= 0 && spell.movingShare < 100 && (!spell.movingShare || spell.castMs && spell.castBreaks.has(CastBreak.move)),
                text("spell ", spell.id.value, " needs a cast that a step breaks"));
            require(spell.missiles ? spell.missiles > 1 && spell.missileGapMs && spell.projectileSpeed > 0 && (effectsOf(spell.id).all!(e => e.targets.shape == Shape.circle) || effectsOf(spell.id).all!(e => e.targets.shape == Shape.target))
                : !spell.missileGapMs, text("spell ", spell.id.value, " needs several missiles that fly at everybody in a circle, or at one target"));
            require((spell.maxUses > 0) == (spell.rechargeMs > 0) && (spell.takesUses || spell.formOf) && (spell.takesUses == 1 || spell.takesUses <= spell.maxUses),
                text("spell ", spell.id.value, " needs maxUses and rechargeMs together"));
            require(effectsOf(spell.id).length + procsOf(spell.id).length > 0 || zonesOf(spell.id).canFind!(z => z.hides || z.enemySpell || z.endSpell || z.softens || z.returns || z.touchSpell || z.friendSpell || z.echoSpell),
                text("spell ", spell.id.value, " does nothing"));
        }
        foreach (ref row; tables.effects)
        {
            const spell = rules.spell(row.spell);
            const where = text("spell_effects of spell ", row.spell.value, ": ");
            if (row.kind == EffectKind.knockBack)
            {
                import std.math : isFinite;
                require(row.direction == DisplaceDirection.awayFromCaster && row.targets.shape != Shape.caster && row.travelStart == 1
                    && !row.travelWaitMs && !row.triggerSpell && !isPassive(row.spell) && !spell.projectileSpeed && row.travelSpeed > 0
                    && isFinite(row.travelSpeed) && row.travelDistance > 0 && isFinite(row.travelDistance), where ~ "a knock back needs a speed and a distance");
            }
            else if (row.direction == DisplaceDirection.awayFromCaster)
            {
                import std.math : isFinite;
                require((row.kind == EffectKind.weaponDamage || row.kind == EffectKind.schoolDamage)
                    && (row.targets.shape == Shape.target || row.targets.shape == Shape.zone) && row.travelStart == 1 && !row.travelWaitMs && effectsOf(row.spell).count!(e => e.kind != EffectKind.spendAura) == 1    // it may first let go of whom it throws
                    && !spell.projectileSpeed && !isPassive(row.spell)
                    && row.travelSpeed > 0 && isFinite(row.travelSpeed)
                    && row.travelDistance > 0 && isFinite(row.travelDistance),
                    where ~ "forced movement needs a single direct targeted damage effect");
            }
            else if (row.kind == EffectKind.pull)
            {
                import std.math : isFinite;
                require(row.direction == DisplaceDirection.towardCaster && row.targets.shape != Shape.caster && row.travelStart == 1
                    && !row.travelWaitMs && row.travelDistance >= 0 && isFinite(row.travelDistance) && effectsOf(row.spell)[$ - 1].id == row.id && !isPassive(row.spell)
                    && row.travelSpeed > 0 && isFinite(row.travelSpeed), where ~ "a pull needs a speed, and comes last");
            }
            else if (row.kind == EffectKind.displace)
            {
                import std.math : isFinite;
                require(row.direction != DisplaceDirection.none && row.direction != DisplaceDirection.towardCaster && row.travelSpeed > 0 && isFinite(row.travelSpeed)
                    && isFinite(row.travelDistance) && (row.direction == DisplaceDirection.towardTarget || row.direction == DisplaceDirection.towardAlly
                        ? row.travelDistance == 0 : row.travelDistance > 0)
                    && row.travelStart > 0 && row.travelStart < 2 && row.travelWaitMs <= 1000, where ~ "invalid displacement");
                if (isSteered(row.direction))
                    require(!spell.range && !spell.flags.has(SpellFlag.facesTarget) &&
                        !spell.flags.has(SpellFlag.centreRange) && !spell.flags.has(SpellFlag.meleeRange)
                        && !isPassive(row.spell), where ~ "directional travel needs no target");
                // Only a held target may follow, once the path has waited.
                const rows = effectsOf(row.spell);
                require(rows.length == 1 || rows.length == 2 && spell.durationMs && (row.travelWaitMs && rows[1].aura == AuraKind.hold && rows[1].targets.shape == Shape.target
                    || rows[1].kind == EffectKind.applyAura && rows[1].targets.shape == Shape.caster), where ~ "a path can only hold its target, or give its caster an aura");
                require(row.targets.shape == Shape.caster
                    && !spell.castMs && !spell.projectileSpeed && !spell.flags.has(SpellFlag.startsAttack)
                    && !spell.flags.has(SpellFlag.stopsAttack) && !spell.flags.has(SpellFlag.finisher)
                    && !spell.flags.has(SpellFlag.refundOnMiss) && !procsOf(row.spell).length,
                    where ~ "displace requires an instant self effect without attacks or procs");
            }
            else if (row.aura == AuraKind.stepsBehind || row.aura == AuraKind.hooks)
                require(isPassive(row.spell) && row.travelStart == 1 && !row.travelWaitMs && row.travelSpeed > 0 && row.travelDistance > 0
                    && (row.aura == AuraKind.hooks ? row.direction == DisplaceDirection.toWall : row.direction == DisplaceDirection.behindTarget && row.within > 0), where ~ "another path for a button is a passive, to a wall or behind a target near by");
            else if (row.aura == AuraKind.anchors)
            {
                import std.math : isFinite;
                require(row.direction == DisplaceDirection.toWall && row.targets.shape == Shape.caster && row.travelStart == 1 && !row.travelWaitMs
                    && row.travelSpeed > 0 && isFinite(row.travelSpeed) && row.travelDistance > 0 && isFinite(row.travelDistance)
                    && tables.spells.all!(s => !shareTag(row.affects, s.tags) || displacement(s.id) && needsTarget(s.id)),
                    where ~ "an anchor goes to a wall, and is for paths that need a target");
            }
            else
                require(row.direction == DisplaceDirection.none && !row.travelSpeed && (!row.travelDistance || row.kind == EffectKind.stepBack)
                    && row.travelStart == 1 && !row.travelWaitMs && (row.aura != AuraKind.hold || displacement(row.spell)),
                    where ~ "unexpected travel parameters");
            require(row.kind != EffectKind.hastenPower || powers[row.power].pointMs && (row.targets.shape == Shape.target || row.targets.shape == Shape.ahead),
                where ~ "hastenPower needs a target and a power that comes in points");
            require(row.kind != EffectKind.hastenCooldown || row.targets.shape == Shape.target && row.min > 0, where ~ "hastenCooldown needs a target and a time");
            require(row.targets.shape != Shape.zone || zonesOf(row.spell).canFind!(z => z.start == ZoneStart.beforeLaunch),
                where ~ "needs a zone before the launch");
            require(!row.targets.looking || row.targets.shape == Shape.circle, where ~ "only a circle can ask who looks");
            require(row.kind != EffectKind.jamLast || row.targets.shape == Shape.target && row.min > 0, where ~ "jamLast needs a target and a time");
            require(row.kind != EffectKind.breakShields || row.targets.shape == Shape.target, where ~ "breakShields needs a target");
            require(!row.locksMs || row.aura == AuraKind.counter, where ~ "locksMs is for a counter");
            require(row.aura != AuraKind.bares || isPassive(row.spell) && row.periodMs, where ~ "bares is a passive, and answers once in a time");
            require((row.moment != Moment.none) == (row.aura == AuraKind.answers) && (row.aura != AuraKind.answers || row.triggerSpell && isPassive(row.spell)), where ~ "answers, and only that, needs a moment and something to set off");
            require(!spreadsOut(row.aura) || row.min > 0 && isPassive(row.spell) && row.targets.radius > 0, where ~ "needs a radius and a share");
            const keys = row.direction == DisplaceDirection.asRunning || row.direction == DisplaceDirection.fromInput;
            require(!row.fromAir || keys, where ~ "only a path that goes as its caster runs can begin in the air");
            require(!row.oncePerFlight || row.fromAir, where ~ "oncePerFlight is for a path that can begin in the air");
            require(!row.leapSpeed || keys, where ~ "only out of a path that goes as its caster runs can one jump");
            require(row.kind != EffectKind.spendAura || (row.targets.shape == Shape.target || row.targets.shape == Shape.zone) && row.affects.length, where ~ "spendAura needs a target and tags");
            require(!spell.flags.has(SpellFlag.channelled) || row.targets.shape == Shape.target && row.kind == EffectKind.applyAura && spell.durationMs && !spell.castMs
                && (spell.castBreaks.has(CastBreak.move) || spell.flags.has(SpellFlag.facesTarget)) && spell.globalCooldownMs,
                where ~ "a held spell is only an aura on one enemy, with a duration, and ends with a step or a look away");
            require(!spell.flags.has(SpellFlag.endsWhenTouched) || row.targets.shape == Shape.caster, where ~ "endsWhenTouched is for the caster's own aura");
            require(row.kind != EffectKind.none, where ~ "needs a kind");
            require((row.kind == EffectKind.applyAura) == (row.aura != AuraKind.none),
                where ~ "applyAura, and only that, needs an aura");
            require(row.targets.shape != Shape.circle && row.targets.shape != Shape.ahead && row.targets.shape != Shape.allies && row.targets.shape != Shape.line || row.targets.radius > 0, where ~ "a circle needs a radius");
            require((row.targets.shape == Shape.line) == (row.targets.width > 0), where ~ "a line, and only that, needs a width");
            require(!row.heldMost || spell.holdMs, where ~ "heldMost needs a cast that can be held");
            require((row.aura == AuraKind.burns) == (row.feeds > 0) && (row.aura != AuraKind.burns || row.min > 0 && row.targets.shape == Shape.caster && spell.durationMs && powers[row.power].maximum), where ~ "burns lives on a power of its own unit");
            require(row.kind != EffectKind.bleedOut && row.kind != EffectKind.stepBehind || row.targets.shape == Shape.target, where ~ "needs a target");
            require(row.kind != EffectKind.stepBack || row.targets.shape == Shape.caster && row.travelDistance > 0, where ~ "stepBack moves its caster by a distance");
            require(row.kind != EffectKind.stepBehind || zonesOf(spell.formOf).canFind!(z => z.steps), where ~ "stepBehind is a form of a button that leaves a place with steps");
            require(!helps(row.spell) || !isHarmful(row.spell), where ~ "a spell is for a friend or for an enemy");
            require(!row.divided || row.targets.shape == Shape.allies && row.kind == EffectKind.heal, where ~ "only healing for all allies can be shared");
            require(row.kind != EffectKind.dispel && row.aura != AuraKind.healWhenHit && (row.aura != AuraKind.savesFromDeath || isPassive(row.spell)) || row.targets.shape == Shape.ally,
                where ~ "wards, rescue and cleansing are for a friend");
            require(row.aura != AuraKind.leech || row.targets.shape == Shape.target, where ~ "leech lies on an enemy");
            require(!row.paysOnce || row.aura == AuraKind.leech, where ~ "only leech can pay once");
            require(row.aura != AuraKind.stores || row.min > 0 && row.triggerSpell && rules.spell(row.triggerSpell).maxStacks > 1 && effectsOf(row.triggerSpell).length == 1
                && effectsOf(row.triggerSpell)[0].min > 0, where ~ "stores fills the stacks of an aura with one amount");
            require(!row.prepared && !row.usesUp && !row.perAura || row.kind == EffectKind.heal && (row.prepared > 1 || row.perAura > 0 && row.min > 0) && row.affects.length, where ~ "prepared is for a heal, and asks for an aura");
            require(!row.healsFriends || row.kind == EffectKind.schoolDamage, where ~ "only damage heals friends");
            require((row.kind == EffectKind.turnBack) == (row.backMs > 0) && row.backMs <= longestPastMs && (!row.backMs || row.targets.shape == Shape.ally && row.min > 0), where ~ "turnBack needs a friend, a most, and no more time than is remembered");
            require(row.aura != AuraKind.sharesPain && row.aura != AuraKind.sharesFate || spell.durationMs && row.min > 0 && row.min <= 100
                && row.targets.shape == (row.aura == AuraKind.sharesPain ? Shape.ally : Shape.caster), where ~ "a share of damage, for a while");
            require(!row.grows || row.aura == AuraKind.periodicDamage, where ~ "only ticks of damage grow");
            require(row.aura == AuraKind.counter ? (row.targets.shape == Shape.caster || row.targets.shape == Shape.ally) && (row.triggerSpell ? !isHarmful(row.triggerSpell) || effectsOf(row.triggerSpell).all!(e => e.targets.shape == Shape.circle) : row.aimedOnly || row.spendsPower || row.sendsBack)
                && spell.durationMs && effectsOf(row.spell).all!(e => e.id == row.id || e.kind == EffectKind.removeMechanics && e.targets.shape == Shape.caster) && (!row.spendsPower || row.min >= 1 && powers[row.power].maximum) : !row.sendsBack && !row.aimedOnly && !row.spendsPower && (!row.beyond || row.aura == AuraKind.modDoneAtPercent), where ~ "a counter is alone in its aura, on a friend, ends by itself and gives something");
            require(row.kind != EffectKind.swapPlaces || row.targets.shape == Shape.target && effectsOf(row.spell).length == 1, where ~ "swapPlaces is alone, with one enemy");
            require(row.aura != AuraKind.weakPoint || row.targets.shape == Shape.caster && row.min > 0 && row.min < 100 && combat.earnedCritFactor, where ~ "a weak point is a part of all health, where critical hits are earned");
            require(row.aura != AuraKind.fends && row.aura != AuraKind.woundsFeed || row.targets.shape == Shape.caster && row.min > 0 && row.min <= 100, where ~ "a share or an amount for its own unit");
            require(row.aura != AuraKind.aloft && row.aura != AuraKind.castsMoving || row.targets.shape == Shape.caster, where ~ "is for the caster");
            require(row.aura != AuraKind.sharesHealing && row.aura != AuraKind.brands || row.targets.shape == Shape.ally, where ~ "is for a friend");
            require(row.kind != EffectKind.raise || row.targets.shape == Shape.ally && row.min > 0 && row.min <= 100 && spell.flags.has(SpellFlag.othersOnly)
                && effectsOf(row.spell).all!(e => e.id == row.id || e.targets.shape == Shape.caster), where ~ "whoever raises a friend does nothing else to them");
            require(row.kind != EffectKind.keepsOnly || row.targets.shape == Shape.caster && row.min > 0 && row.min < 100, where ~ "keepsOnly is a price for the caster");
            require(row.aura != AuraKind.puppet || row.targets.shape == Shape.target && spell.durationMs, where ~ "a puppet is an enemy, for a while");
            require(row.aura != AuraKind.brands || row.triggerSpell && spell.durationMs, where ~ "brands with triggerSpell, for a while");
            require(row.aura != AuraKind.keepsSpare || row.targets.shape == Shape.caster && row.triggerSpell && effectsOf(row.triggerSpell).length == 1
                && effectsOf(row.triggerSpell)[0].aura == AuraKind.absorb, where ~ "spare healing becomes one shield");
            require(!row.catchMs || row.aura == AuraKind.absorb && spell.durationMs && spell.cooldownMs, where ~ "catchMs is for a shield with a cooldown");
            require(!row.mostOnSelf || row.kind == EffectKind.turnBack, where ~ "mostOnSelf is for turnBack");
            require(row.aura != AuraKind.hungers || row.targets.shape == Shape.caster && row.min > 0
                && tables.spells.all!(s => !shareTag(row.affects, s.tags) || effectsOf(s.id).canFind!(e => e.aura == AuraKind.eats)), where ~ "hungers is for spells that eat");
            require(row.property < SpellProperty.effect1 || tables.spells.all!(s => !shareTag(row.affects, s.tags) || effectsOf(s.id).length > row.property - SpellProperty.effect1
                || row.property == SpellProperty.effect1 && zonesOf(s.id).canFind!(z => z.softens || z.luck)),
                where ~ "changes a row that a spell in affects does not have");
            require(!row.frontOnly || row.aura == AuraKind.absorb, where ~ "only a shield has a front");
            require(row.aura != AuraKind.absorb || !row.triggerSpell || isHarmful(row.triggerSpell) && !displacement(row.triggerSpell) && !forcesTarget(row.triggerSpell),
                where ~ "a shield strikes back with something for one enemy");
            require((row.aura != AuraKind.mark && row.aura != AuraKind.silence) || row.targets.shape == Shape.target, where ~ "marks and silence are for one enemy");
            require(row.aura != AuraKind.mark || !spell.mechanic, where ~ "a mark has no mechanic, or what ends that would take the marks away");
            require(row.kind != EffectKind.moveShield || row.targets.shape == Shape.ally && row.triggerSpell && row.affects.length
                && spell.flags.has(SpellFlag.othersOnly) && row.min >= 0 && !isHarmful(row.triggerSpell)
                && effectsOf(row.triggerSpell).canFind!(e => e.aura == AuraKind.absorb), where ~ "moveShield gives another unit the aura of triggerSpell");
            require(!row.targets.everywhere || row.targets.shape == Shape.circle, where ~ "only a circle reaches everywhere");
            require(row.targets.innerRadius >= 0 && (!row.targets.innerRadius || row.targets.innerRadius < row.targets.radius),
                where ~ "an inner radius lies inside the circle");
            const bans = row.aura == AuraKind.noSteps || row.aura == AuraKind.noUse, gathers = row.aura == AuraKind.gathers;
            require(!row.graceMs || (bans || gathers) && row.graceMs < spell.durationMs, where ~ "graceMs is the beginning of what gathers or forbids");
            require(!gathers || row.targets.shape == Shape.target && spell.maxStacks > 1 && spell.durationMs && procsOf(row.spell).canFind!(p => p.on.has(ProcOn.expired)), where ~ "gathers sits on an enemy, has stacks and leaves something when it ends");
            require(!bans || row.targets.shape == Shape.target && row.min > 0 && spell.durationMs && row.triggerSpell && rules.spell(row.triggerSpell).marks, where ~ "what is forbidden is forbidden to an enemy, for a while, and sets off marks");
            require(row.kind != EffectKind.triggerSpell || row.triggerSpell, where ~ "triggerSpell needs a spell");
            const triggers = row.aura == AuraKind.periodicTrigger;
            require(!triggers || row.triggerSpell && row.periodMs > 0 && row.targets.shape == Shape.caster,
                where ~ "periodicTrigger sits on the caster and needs a spell and a period");
            require(!row.onceEach || triggers, where ~ "onceEach is for periodicTrigger");
            const ties = row.aura == AuraKind.tether;
            const bites = row.aura == AuraKind.eats;
            require(!bites || row.snapsAt > spell.range && row.triggerSpell && row.targets.shape == Shape.target && spell.durationMs, where ~ "eats sits on an enemy, ends by itself and feeds its caster");
            require(bites || ties ? bites || row.snapsAt > spell.range && (row.triggerSpell && row.targets.shape == Shape.target || !row.triggerSpell && row.targets.shape == Shape.ally) && spell.durationMs : !row.snapsAt,
                where ~ "a tether snaps beyond its range, ends by itself and sets something off");
            if (row.triggerSpell && row.aura != AuraKind.overrides)
            {
                require(triggers || ties || bites || row.aura == AuraKind.absorb || row.aura == AuraKind.counter || row.aura == AuraKind.stores || row.aura == AuraKind.brands || row.aura == AuraKind.keepsSpare || row.aura == AuraKind.answers || row.aura == AuraKind.binds || row.aura == AuraKind.outlives || row.aura == AuraKind.twice || row.aura == AuraKind.strikesBack || row.aura == AuraKind.opensWounds || row.aura == AuraKind.noSteps || row.aura == AuraKind.noUse || row.kind == EffectKind.moveShield || row.kind == EffectKind.spendAura || row.kind == EffectKind.triggerSpell || row.direction == DisplaceDirection.awayFromCaster, where ~ "nothing sets off triggerSpell");
                // What is set off sets off nothing more, so nothing can go on for ever. A shield ends when it is used up.
                require(!displacement(row.triggerSpell) && !forcesTarget(row.triggerSpell) && (!isAnswered(rules, row.triggerSpell) || bites || row.aura == AuraKind.absorb || row.aura == AuraKind.opensWounds || row.aura == AuraKind.strikesBack || row.kind == EffectKind.spendAura || row.kind == EffectKind.triggerSpell || triggers)
                    && !effectsOf(row.triggerSpell).canFind!(e => e.triggerSpell || !triggers && e.kind == EffectKind.pull || e.kind == EffectKind.knockBack),
                    where ~ "triggerSpell must end there");
            }
            require(row.aura != AuraKind.periodicDamage && row.aura != AuraKind.periodicHeal || row.periodMs > 0 && spell.durationMs >= row.periodMs,
                where ~ "needs a period no longer than the duration");
            const modifier = row.aura == AuraKind.modifierFlat || row.aura == AuraKind.modifierPercent;
            require((modifier || row.kind == EffectKind.resetCooldown || row.kind == EffectKind.hastenCooldown || row.kind == EffectKind.moveShield || row.kind == EffectKind.spendAura || row.aura == AuraKind.treatsFrozen || row.aura == AuraKind.uninterrupted || row.aura == AuraKind.stores || row.aura == AuraKind.forbids || row.aura == AuraKind.gathers || row.aura == AuraKind.sure || row.aura == AuraKind.strikesBack || row.aura == AuraKind.weakPoint || row.aura == AuraKind.sharesFate || row.aura == AuraKind.anchors || row.aura == AuraKind.hungers || needsButtons(row.aura) || namesButton(row.aura) || row.prepared || row.perAura) == (row.affects.length > 0)
                || row.healsFriends || row.aura == AuraKind.answers || row.aura == AuraKind.revealed || row.aura == AuraKind.modPowerRegenPercent || row.aura == AuraKind.modDoneAtPercent || modifier && (row.property == SpellProperty.cooldown || row.property == SpellProperty.procChance || row.fromRange), where ~ "modifiers, resetCooldown, hastenCooldown, moveShield, spendAura, treatsFrozen, uninterrupted, forbids, anchors and hungers need affects");
            require(!needsButtons(row.aura) || isPassive(row.spell) && isRight(row), where ~ "what changes a kind of button is a passive with a share or a time");
            require(!row.atMaxStacks || spell.maxStacks > 1 && (modifier || row.kind == EffectKind.resetCooldown) || row.aura == AuraKind.brands,
                where ~ "atMaxStacks needs a stacking modifier or resetCooldown");
            require(row.kind != EffectKind.restoreUse || procsOf(row.spell).canFind!(p => p.on.has(ProcOn.periodic)),
                where ~ "restoreUse needs a periodic proc");
            require(row.aura != AuraKind.treatsFrozen || spell.charges > 0, where ~ "treatsFrozen needs charges");
            require(row.targets.shape != Shape.caster || !isHelpless(row.aura) && !(row.aura == AuraKind.modDamageTakenPercent && row.max > 0)
                || spell.flags.has(SpellFlag.cannotCancel) || effectsOf(row.spell).canFind!(e => e.aura == AuraKind.schoolImmunity),
                where ~ "what harms the caster and does not protect it needs cannotCancel");
            require(row.against == TargetState.any || modifier
                && (row.property == SpellProperty.damage || row.property == SpellProperty.critChance),
                where ~ "only modifiers of damage and critChance can ask about the target");
        }
        foreach (ref row; tables.effects)
            require(row.direction != DisplaceDirection.throughTarget || pathOf(row.spell), text("spell ", row.spell.value, " needs a row in spell_paths"));
        foreach (ref row; tables.procs)
        {
            const where = text("spell_procs of spell ", row.spell.value, ": ");
            require(!displacement(row.trigger) && (!forcesTarget(row.trigger) || row.on.has(ProcOn.broken) && !row.tags.length)
                && !effectsOf(row.trigger).canFind!(e => e.kind == EffectKind.pull || e.kind == EffectKind.knockBack && !(row.on.has(ProcOn.broken) && !row.tags.length) || e.triggerSpell && e.aura != AuraKind.overrides && e.aura != AuraKind.noSteps && e.aura != AuraKind.noUse), where ~ "travel cannot be triggered");
            const hands = row.on.has(ProcOn.mainHand) || row.on.has(ProcOn.offHand);
            if (row.on.has(ProcOn.periodic) && row.requiresAura)
                require(effectsOf(row.requiresAura).canFind!(e => e.aura == AuraKind.periodicDamage || e.aura == AuraKind.periodicHeal), where ~ "periodic needs an aura that hurts or heals");
            else if (row.on.has(ProcOn.periodic))
                require(spell(row.trigger).maxUses && effectsOf(row.spell).canFind!(e => e.kind == EffectKind.restoreUse)
                    && effectsOf(row.spell).canFind!(e => e.aura == AuraKind.periodicDamage),
                    where ~ "periodic needs a tick, restoreUse and a spell with stored uses");
            require(!row.on.has(ProcOn.broken) || !effectsOf(row.trigger).canFind!(e => e.targets.shape != Shape.caster && (row.tags.length || e.targets.shape != Shape.circle)),
                where ~ "a broken shield sets off only what its owner gets");
            require(!row.requiresAura || row.on.has(ProcOn.spell) || row.on.has(ProcOn.periodic), where ~ "requiresAura needs on = spell or periodic");
            require(!row.on.has(ProcOn.expired) || (!isHarmful(row.trigger) || isHarmful(row.spell)) && spell(row.spell).durationMs, where ~ "what runs out leaves something on its own unit");
            require(!row.on.has(ProcOn.full) || (row.tags.length || spell(row.spell).maxStacks > 1) && !spell(row.trigger).tags.length && row.chance == 100, where ~ "full needs stacks, and sets off something without tags");
            require((!row.on.has(ProcOn.struck) && !(row.on.has(ProcOn.periodic) && row.requiresAura)) || effectsOf(row.trigger).length && effectsOf(row.trigger).all!(e => e.targets.shape == Shape.caster),
                where ~ "whoever is struck, or whose aura hurts, gets something for itself");
            require(!row.on.has(ProcOn.used) || spell(row.trigger).maxStacks > 1 && effectsOf(row.trigger).all!(e => e.targets.shape == Shape.caster), where ~ "what a used light sets off counts on its own unit");
            require(!row.everyMs || row.on.has(ProcOn.struck), where ~ "everyMs is for whoever is struck");
            require(hands || row.on.has(ProcOn.struck) || row.on.has(ProcOn.full) || row.on.has(ProcOn.used) || row.on.has(ProcOn.expired) || row.on.has(ProcOn.periodic) || row.on.has(ProcOn.spell) || row.on.has(ProcOn.broken), where ~ "needs on");
            require((row.on.has(ProcOn.spell) || row.on.has(ProcOn.broken) && !effectsOf(row.spell).canFind!(e => e.aura == AuraKind.absorb)) == (row.tags.length > 0) || row.on.has(ProcOn.full),
                where ~ "on = spell or broken, and only that, needs tags, but for a full count and a shield that answers to its own end");
            require(row.asks == Doing.anything || row.on.has(ProcOn.spell) && row.harmfulOnly, where ~ "asks is about an enemy who is struck");
            require(row.perMinute == 0 || hands && !row.on.has(ProcOn.spell), where ~ "perMinute is for weapons");
            require(!row.fromTriggered || !isAnswered(rules, row.trigger),
                where ~ "no proc may answer what a triggered spell triggers, or it could go on for ever");
        }
        bool[ClassId] bound;
        foreach (ref row; tables.classSpells)
            if (auto effect = displacement(row.spell))
                if (effect.direction == DisplaceDirection.fromInput)
                {
                    require(row.class_ !in bound, text("multiple directional spells for class ", row.class_.value));
                    bound[row.class_] = true;
                }
        foreach (ref class_; tables.classes)
            require(tables.classSpells.canFind!(row => row.class_ == class_.id),
                text("class ", class_.id.value, " has no spells"));
    }
}

/// A button that becomes another one, and what a talent teaches.
private void checkForms(const Rules rules)
{
    void require(bool condition, lazy string message)
    {
        if (!condition)
            throw new RulesException(message);
    }

    with (rules)
    {
        foreach (ref row; tables.spells)
            if (row.formOf)
            {
                const base = rules.spell(row.formOf);
                require(!base.formOf && !isPassive(row.id) && !isPassive(base.id) && base.maxUses == row.maxUses && base.rechargeMs == row.rechargeMs
                    && (helps(base.id) == helps(row.id) || effectsOf(row.id).all!(e => e.targets.shape == Shape.allies)) && isSteered(displacement(base.id)) == isSteered(displacement(row.id)),
                    text("spell ", row.id.value, " needs a button of its own kind, with the same stored uses"));
                require(!tables.classSpells.canFind!(known => known.spell == row.id),
                    text("spell ", row.id.value, " is a form, and nobody has it by itself"));
            }
        foreach (ref row; tables.effects)
            require(row.aura == AuraKind.overrides ? row.triggerSpell && row.targets.shape == Shape.caster && (rules.spell(row.triggerSpell).formOf || tables.spells.canFind!(s => s.formOf == row.triggerSpell))
                : !row.triggerSpell || !rules.spell(row.triggerSpell).formOf || row.aura == AuraKind.opensWounds,
                text("spell_effects of spell ", row.spell.value, ": overrides is an aura of its own unit that names what a button becomes"));
        foreach (ref row; tables.effects)
            require(!row.insteadOf || row.aura == AuraKind.overrides && !row.needsPower && baseOf(rules.spell(row.insteadOf)) == baseOf(rules.spell(row.triggerSpell)),
                text("spell_effects of spell ", row.spell.value, ": insteadOf is another form of the same button"));
        foreach (ref row; tables.effects)
            if (row.whenEmpty)
            {
                const where = text("spell_effects of spell ", row.spell.value, ": ");
                require(row.aura == AuraKind.overrides && !row.needsPower && rules.spell(row.triggerSpell).formOf, where ~ "whenEmpty is a form of a button, and needs nothing else");
                const form = rules.spell(row.triggerSpell), base = rules.spell(row.insteadOf ? row.insteadOf : form.formOf);
                require(base.maxUses && base.takesUses || base.cost, where ~ "whenEmpty is for a button that takes stored uses or power");
                require(!form.cost && !form.costPercent && !form.marks && (!form.maxUses || !form.takesUses) && !form.cooldownMs
                    && !form.flags.has(SpellFlag.ownCooldown) && !form.flags.has(SpellFlag.usesAllPower) && !form.flags.has(SpellFlag.finisher),
                    where ~ "what a button is when it is empty costs nothing and has no cooldown");
                require(tables.effects.count!(other => other.whenEmpty && other.spell == row.spell && other.insteadOf == row.insteadOf && rules.spell(other.triggerSpell).formOf == form.formOf) == 1, where ~ "one form is enough for an empty button");
            }
        foreach (ref row; tables.talents)
            require((row.laterMs > 0) == (row.laterSpell.value > 0) && (!row.laterSpell || isPassive(row.spell) && isPassive(row.laterSpell))
                && !rules.spell(row.spell).formOf && talentRow(row.row).id && !tables.classSpells.canFind!(known => known.spell == row.spell && (!row.class_ || known.class_ == row.class_)),
                text("talent ", row.id.value, " needs a spell that its class does not have already"));
    }
}

private void checkZones(const Rules rules)
{
    void require(bool condition, lazy string message)
    {
        if (!condition)
            throw new RulesException(message);
    }

    with (rules)
    {
        foreach (i, ref row; tables.zones)
        {
            const spell = rules.spell(row.spell);
            const where = text("spell_zones of spell ", row.spell.value, ": ");
            const casts = row.start == ZoneStart.beforeLaunch;
            if (row.place == ZonePlace.path)
            {
                require(row.start == ZoneStart.launched && row.shape == ZoneShape.line && row.width > 0 && !row.length && row.count == 1 && pathOf(row.spell)
                    && row.enemySpell && row.periodMs && row.durationMs && !row.endSpell && !row.crossSpell && !row.useSpell && !row.touchSpell && !row.bound
                    && !row.returns && !row.luck && !row.hides && !row.softens, where ~ "what lies on a path only strikes enemies again and again");
                continue;
            }
            require(row.shape == ZoneShape.circle ? row.radius > 0 && !row.length && !row.width : !row.radius && row.length > 0 && row.width > 0,
                where ~ "a circle needs a radius, and a line a length and a width");
            const stays = row.start == ZoneStart.launched;
            require(!row.leads || casts, where ~ "only what is laid before the launch can aim ahead");
            require(row.innerRadius >= 0 && (!row.innerRadius || stays && row.innerRadius < row.radius && row.endSpell && !row.pushSpeed && !row.pullSpeed), where ~ "a ring is a circle with a smaller one left out, that strikes at its end");
            require(stays ? (row.shape == ZoneShape.circle ? row.count == 1 || row.count && row.touchSpell : row.count && row.endSpell && row.place == ZonePlace.target && !row.hides && !row.enemySpell
                    && !row.litSpell && !row.crossSpell && !row.useSpell && !row.bound && !row.softens && !row.pullSpeed && !row.pushSpeed && !row.returns)
                && (row.touchSpell ? row.away >= 0 && (row.away > 0 || row.count == 1) && !row.returns && row.shape == ZoneShape.circle : !row.away) && row.durationMs && (!row.restMs || (row.returns || row.steps || row.crushRadius) && row.restMs < row.durationMs) && !row.leadMs && !row.ownerSpell
                && (row.enemySpell || row.friendSpell ? row.periodMs > 0 : !row.periodMs) && (row.echoes.length > 0) == (row.echoSpell.value > 0) && (row.litBy.length > 0) == (row.litSpell.value > 0)
                && (row.hides || row.enemySpell || row.endSpell || row.crossSpell || row.useSpell || row.touchSpell || row.luck || row.bound || row.softens || row.returns || row.steps || row.onlyStands || row.friendSpell || row.echoSpell) && row.returns >= 0 && (!row.returns || row.place == ZonePlace.caster) && row.softens >= 0 && row.softens <= 100 && (!row.pullSpeed || row.endSpell && row.pullSpeed > 0) &&
                (row.pushSpeed > 0) == (row.pushYards > 0) && (!row.pushSpeed || row.endSpell && !row.pullSpeed) : row.place == ZonePlace.caster && !row.hides && !row.enemySpell && !row.periodMs && !row.litBy.length && !row.litSpell
                    && !row.endSpell && !row.crossSpell && !row.useSpell && !row.bound && !row.pullSpeed && !row.pushSpeed && !row.pushYards && !row.softens && !row.returns && !row.touchSpell && !row.luck && !row.steps,
                where ~ "launched is a circle that stays, or lines that strike at their end. Only that hides, touches enemies, can be lit and brings back");
            require(row.luck >= 0 && row.luck <= 100 && (row.luck > 0) == (row.luckSpell.value > 0) && (!row.luck || !effectsOf(row.luckSpell).canFind!(e => e.targets.shape != Shape.caster)),
                where ~ "luck needs a chance and something for its owner");
            require(!row.crushRadius || stays && row.shape == ZoneShape.circle && row.crushRadius > 0, where ~ "only a circle that stays can be trodden on");
            require(!row.friendSpell || helps(row.friendSpell) && !displacement(row.friendSpell), where ~ "friendSpell helps one friend");
            require(!row.breaksAt || stays && row.breaksAt > 0 && row.breaksAt <= 100, where ~ "breaksAt is a share of health");
            require(!row.caughtSpell || row.endSpell && !effectsOf(row.caughtSpell).canFind!(e => e.targets.shape != Shape.caster), where ~ "caughtSpell gives its owner something for what endSpell hit");
            foreach (set; [row.enemySpell, row.litSpell, row.touchSpell])
                require(!set || !displacement(set) && !rules.spell(set).tags.length && !effectsOf(set).canFind!(e => e.targets.shape != Shape.target || e.triggerSpell),
                    where ~ "what a place sets off is for one enemy, and sets off nothing more");
            require(!row.restSpell || stays && row.endSpell && row.shape == ZoneShape.circle, where ~ "restSpell is for whom endSpell leaves out");
            foreach (set; [row.endSpell, row.restSpell, row.crossSpell, row.useSpell])
                require(!set || !displacement(set) && (!forcesTarget(set) || set == row.endSpell && !row.pushSpeed && !row.pullSpeed) && !effectsOf(set).canFind!(e => e.targets.shape != Shape.target || e.triggerSpell),
                    where ~ "what a place does to somebody is for one enemy");
            if (stays)
                continue;
            require(casts == (row.shape == ZoneShape.line) && (!casts || spell.castMs && row.leadMs && row.leadMs <= spell.castMs && zonesOf(row.spell).length == 1
                && effectsOf(row.spell).canFind!(e => e.targets.shape == Shape.zone)), where ~ "beforeLaunch needs one line, a cast, a lead and an effect inside");
            require(!casts || spell.flags.has(SpellFlag.centreRange) && spell.range <= row.length, where ~ "the line must be as long as the range, from centre to centre");
            require(casts ? row.count == 1 && !row.away && !row.durationMs && !row.restMs && !row.ownerSpell
                : row.count && row.away >= 0 && row.durationMs > row.restMs && !row.leadMs && row.ownerSpell, where ~ "columns of the other kind of start");
            require(casts || !effectsOf(row.ownerSpell).canFind!(e => e.targets.shape != Shape.caster) && !displacement(row.ownerSpell)
                && effectsOf(row.ownerSpell).length, where ~ "ownerSpell is only for the owner");
        }
        foreach (ref row; tables.dampening)
            require(row.everyMs && rules.spell(row.spell).maxStacks > 1 && !effectsOf(row.spell).canFind!(e => e.targets.shape != Shape.caster), "dampening needs a time, and an aura that stacks on its own unit");
    }
}

private bool spreadsOut(AuraKind kind) pure nothrow @nogc
{
    return kind == AuraKind.spreads || kind == AuraKind.chains || kind == AuraKind.sharesShield;
}

/// Those that say in affects which button they are for.
private bool namesButton(AuraKind kind) pure nothrow @nogc
{
    return kind == AuraKind.spreads || kind == AuraKind.sharesShield || kind == AuraKind.twice || kind == AuraKind.stepsBehind || kind == AuraKind.hooks || kind == AuraKind.bares;
}
