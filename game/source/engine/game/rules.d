/// The tables, checked and indexed. Shared by every match and never changed.
module engine.game.rules;

import engine.game.defs;
import std.algorithm : all, any, canFind;
import std.conv : text;

/// The tables contradict themselves.
final class RulesException : Exception
{
    this(string message) pure @safe
    {
        super(message);
    }
}

final class Rules
{
    Tables tables;
    CombatRulesDef combat;
    TuningDef tuning;
    MovementDef movement;
    PowerDef[Power.max + 1] powers;
    private size_t[SpellId] spellAt;
    private SpellEffectDef[][SpellId] effectsBySpell;
    private SpellProcDef[][SpellId] procsBySpell;
    private SpellZoneDef[][SpellId] zonesBySpell;

    this(Tables tables) @safe
    {
        this.tables = tables;
        foreach (i, ref spell; tables.spells)
            spellAt[spell.id] = i;
        foreach (effect; tables.effects)
            effectsBySpell[effect.spell] ~= effect;
        foreach (proc; tables.procs)
            procsBySpell[proc.spell] ~= proc;
        foreach (zone; tables.zones)
            zonesBySpell[zone.spell] ~= zone;
        if (tables.combatRules.length != 1)
            throw new RulesException("combat_rules must have exactly one row");
        combat = tables.combatRules[0];
        if (tables.tuning.length != 1)
            throw new RulesException("tuning must have exactly one row");
        tuning = tables.tuning[0];
        if (tables.movement.length != 1)
            throw new RulesException("movement must have exactly one row");
        movement = tables.movement[0];
        foreach (power; tables.powers)
            powers[power.power] = power;
        check();
    }

@safe:

    ref const(SpellDef) spell(SpellId id) const pure
    {
        if (auto at = id in spellAt)
            return tables.spells[*at];
        throw new RulesException(text("no spell ", id.value));
    }

    const(SpellEffectDef)[] effectsOf(SpellId id) const pure
    {
        if (auto found = id in effectsBySpell)
            return *found;
        return null;
    }

    /// Rows are numbered from 1 in order.
    ref const(SpellEffectDef) effect(EffectId id) const pure
    {
        return tables.effects[id.value - 1];
    }

    const(SpellProcDef)[] procsOf(SpellId id) const pure
    {
        if (auto found = id in procsBySpell)
            return *found;
        return null;
    }

    /// Rows are numbered from 1 in order.
    ref const(SpellZoneDef) zone(ZoneDefId id) const pure
    {
        return tables.zones[id.value - 1];
    }

    const(SpellZoneDef)[] zonesOf(SpellId id) const pure
    {
        if (auto found = id in zonesBySpell)
            return *found;
        return null;
    }

    /// What it does on its way, or null.
    const(SpellPathDef)* pathOf(SpellId id) const pure
    {
        foreach (i, ref row; tables.paths)
            if (row.spell == id)
                return &tables.paths[i];
        return null;
    }

    /// Null for a number that is nobody's: it can come from a player.
    const(TalentDef)* findTalent(TalentId id) const pure
    {
        foreach (i, ref row; tables.talents)
            if (row.id == id)
                return &tables.talents[i];
        return null;
    }

    ref const(TalentDef) talent(TalentId id) const pure
    {
        if (const found = findTalent(id))
            return *found;
        throw new RulesException(text("no talent ", id.value));
    }

    ref const(TalentRowDef) talentRow(TalentRowId id) const pure
    {
        foreach (ref row; tables.talentRows)
            if (row.id == id)
                return row;
        throw new RulesException(text("no talent row ", id.value));
    }

    bool exists(SpellId id) const pure
    {
        return (id in spellAt) !is null;
    }

    ref const(ClassDef) class_(ClassId id) const pure
    {
        foreach (ref row; tables.classes)
            if (row.id == id)
                return row;
        throw new RulesException(text("no class ", id.value));
    }

    ref const(DiminishingGroupDef) diminishing(DiminishingId id) const pure
    {
        foreach (ref row; tables.diminishingGroups)
            if (row.id == id)
                return row;
        throw new RulesException(text("no diminishing group ", id.value));
    }

    /// The class's own value, without gear, talents or conversions.
    double classStat(ClassId class_, ubyte level, Stat stat) const pure
    {
        foreach (ref row; tables.classStats)
            if (row.class_ == class_ && row.level == level && row.stat == stat)
                return row.value;
        return 0;
    }

    /// Null when the hand is empty.
    const(WeaponDef)[] weapon(ClassId class_, Hand hand) const pure
    {
        foreach (i, ref row; tables.weapons)
            if (row.class_ == class_ && row.hand == hand)
                return tables.weapons[i .. i + 1];
        return null;
    }

    bool isPassive(SpellId id) const pure
    {
        return spell(id).flags.has(SpellFlag.passive);
    }

    /// Does it do anything to an enemy?
    bool isHarmful(SpellId id) const pure
    {
        foreach (ref effect; effectsOf(id))
            if (effect.targets.shape == Shape.target || effect.targets.shape == Shape.circle || effect.targets.shape == Shape.zone)
                return true;
        return false;
    }

    /// Is it for a chosen friend?
    bool helps(SpellId id) const pure
    {
        foreach (ref effect; effectsOf(id))
            if (effect.targets.shape == Shape.ally || effect.direction == DisplaceDirection.towardAlly)
                return true;
        return false;
    }

    const(SpellEffectDef)* displacement(SpellId id) const pure @safe
    {
        const rows = effectsOf(id);
        return rows.length && rows[0].kind == EffectKind.displace ? &rows[0] : null;
    }

    bool forcesTarget(SpellId id) const pure @safe
    {
        const rows = effectsOf(id);
        return rows.length && rows[0].direction == DisplaceDirection.awayFromCaster;
    }

    bool needsTarget(SpellId id) const pure
    {
        foreach (ref effect; effectsOf(id))
            if (effect.targets.shape == Shape.target || effect.targets.shape == Shape.ally || effect.targets.shape == Shape.zone || effect.direction == DisplaceDirection.towardTarget ||
                effect.direction == DisplaceDirection.throughTarget || effect.direction == DisplaceDirection.towardAlly ||
                effect.direction == DisplaceDirection.awayFromTarget)
                return true;
        return false;
    }

    const(PowerGainDef)* secondary(ClassId owner) const pure
    {
        foreach (i, ref row; tables.powerGains)
            if (row.class_ == owner)
                return &tables.powerGains[i];
        return null;
    }

    /// The movement key is separate from the bar.
    SpellId directionalSpell(ClassId owner, ubyte level) const pure
    {
        foreach (ref row; tables.classSpells)
            if (row.class_ == owner && row.level <= level)
                if (auto effect = displacement(row.spell))
                    if (effect.direction == DisplaceDirection.fromInput)
                        return row.spell;
        return SpellId.init;
    }

    /// What the loader cannot see, because each row alone is fine.
    private void check() const
    {
        void require(bool condition, lazy string message)
        {
            if (!condition)
                throw new RulesException(message);
        }

        import engine.game.powers : stages;
        foreach (i, ref row; tables.powerGains)
        {
            const def = powers[row.power];
            require(secondary(row.class_) == &tables.powerGains[i] && row.power != class_(row.class_).power &&
                def.maximum && def.maximum <= ubyte.max && def.maximum % stages == 0 && row.atStart <= def.maximum &&
                !def.perSecond && !def.spiritFactor && !def.pointMs,
                text("invalid secondary power for class ", row.class_.value));
        }
        foreach (ref row; tables.powers)
            require(!row.pointMs || row.maximum && !row.perSecond && !row.spiritFactor,
                text("powers: ", row.power, " comes back in points or by the second, not both"));
        foreach (ref row; tables.powerSteps)
            require(row.from && row.from <= powers[row.power].maximum && !isHarmful(row.spell) && !isPassive(row.spell)
                && (row.empties || !this.spell(row.spell).durationMs), text("power_steps: spell ", row.spell.value, " needs an amount that can be reached and an aura of its own unit"));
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
        foreach (ref spell; tables.spells)
        {
            require(!spell.marks && !spell.gainsPerMark && !spell.flags.has(SpellFlag.keepsMarks) || spell.marks && needsTarget(spell.id) && !spell.flags.has(SpellFlag.finisher) && !spell.projectileSpeed && !spell.castMs,
                text("spell ", spell.id.value, " can only use up marks at once, on a target"));
            require(spell.minRange >= 0 && spell.minRange <= spell.range &&
                (!spell.minRange || spell.flags.has(SpellFlag.centreRange)) &&
                !(spell.flags.has(SpellFlag.centreRange) && spell.flags.has(SpellFlag.meleeRange)),
                text("spell ", spell.id.value, " has an invalid range"));
            require(!spell.flags.has(SpellFlag.usesAllPower) || spell.cost,
                text("spell ", spell.id.value, " uses all power and needs a least cost"));
            require(!spell.gains || !spell.cost && powers[spell.power].startsEmpty && spell.gains <= powers[spell.power].maximum,
                text("spell ", spell.id.value, " can only add to a power that starts empty, and not cost it too"));
            require(!spell.leapsFrom || spell.flags.has(SpellFlag.meleeRange) && !spell.castMs && !displacement(spell.id), text("spell ", spell.id.value, " can only leap to a neighbour, at once"));
            require(spell.movingShare >= 0 && spell.movingShare < 100 && (!spell.movingShare || spell.castMs && spell.castBreaks.has(CastBreak.move)),
                text("spell ", spell.id.value, " needs a cast that a step breaks"));
            require(!spell.flags.has(SpellFlag.oncePerMatch) || !spell.cooldownMs && !spell.maxUses, text("spell ", spell.id.value, ": what is used once has no cooldown"));
            require((spell.maxUses > 0) == (spell.rechargeMs > 0),
                text("spell ", spell.id.value, " needs maxUses and rechargeMs together"));
            require(effectsOf(spell.id).length + procsOf(spell.id).length > 0 || zonesOf(spell.id).canFind!(z => z.hides || z.endSpell || z.softens || z.returns),
                text("spell ", spell.id.value, " does nothing"));
        }
        foreach (ref row; tables.effects)
        {
            const spell = this.spell(row.spell);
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
                    && (row.targets.shape == Shape.target || row.targets.shape == Shape.zone) && row.travelStart == 1 && !row.travelWaitMs && effectsOf(row.spell).length == 1
                    && !spell.projectileSpeed && !isPassive(row.spell)
                    && row.travelSpeed > 0 && isFinite(row.travelSpeed)
                    && row.travelDistance > 0 && isFinite(row.travelDistance),
                    where ~ "forced movement needs a single direct targeted damage effect");
            }
            else if (row.kind == EffectKind.pull)
            {
                import std.math : isFinite;
                require(row.direction == DisplaceDirection.towardCaster && row.targets.shape != Shape.caster && row.travelStart == 1
                    && !row.travelWaitMs && !row.travelDistance && effectsOf(row.spell)[$ - 1].id == row.id && !isPassive(row.spell)
                    && row.travelSpeed > 0 && isFinite(row.travelSpeed), where ~ "a pull needs a speed, and comes last");
            }
            else if (row.kind == EffectKind.displace)
            {
                import std.math : isFinite;
                require(row.direction != DisplaceDirection.none && row.direction != DisplaceDirection.towardCaster && row.travelSpeed > 0 && isFinite(row.travelSpeed)
                    && isFinite(row.travelDistance) && (row.direction == DisplaceDirection.towardTarget || row.direction == DisplaceDirection.towardAlly
                        ? row.travelDistance == 0 : row.travelDistance > 0)
                    && row.travelStart > 0 && row.travelStart < 2 && row.travelWaitMs <= 1000, where ~ "invalid displacement");
                if (row.direction == DisplaceDirection.fromInput)
                    require(!spell.range && !spell.flags.has(SpellFlag.facesTarget) &&
                        !spell.flags.has(SpellFlag.centreRange) && !spell.flags.has(SpellFlag.meleeRange)
                        && !isPassive(row.spell), where ~ "directional travel needs no target");
                // Only a held target may follow, once the path has waited.
                const rows = effectsOf(row.spell);
                require(rows.length == 1 || rows.length == 2 && row.travelWaitMs && rows[1].aura == AuraKind.hold
                    && rows[1].targets.shape == Shape.target && spell.durationMs, where ~ "a path can only hold its target");
                require(row.targets.shape == Shape.caster
                    && !spell.castMs && !spell.projectileSpeed && !spell.flags.has(SpellFlag.startsAttack)
                    && !spell.flags.has(SpellFlag.stopsAttack) && !spell.flags.has(SpellFlag.finisher)
                    && !spell.flags.has(SpellFlag.refundOnMiss) && !procsOf(row.spell).length,
                    where ~ "displace requires an instant self effect without attacks or procs");
            }
            else
                require(row.direction == DisplaceDirection.none && !row.travelSpeed && !row.travelDistance
                    && row.travelStart == 1 && !row.travelWaitMs && (row.aura != AuraKind.hold || displacement(row.spell)),
                    where ~ "unexpected travel parameters");
            require(row.kind != EffectKind.hastenPower || powers[row.power].pointMs && row.targets.shape == Shape.target,
                where ~ "hastenPower needs a target and a power that comes in points");
            require(row.targets.shape != Shape.zone || zonesOf(row.spell).canFind!(z => z.start == ZoneStart.beforeLaunch),
                where ~ "needs a zone before the launch");
            require(!row.targets.looking || row.targets.shape == Shape.circle, where ~ "only a circle can ask who looks");
            require(row.kind != EffectKind.jamLast || row.targets.shape == Shape.target && row.min > 0, where ~ "jamLast needs a target and a time");
            require(row.kind != EffectKind.spendAura || row.targets.shape == Shape.target && row.affects.length && row.triggerSpell, where ~ "spendAura needs a target, tags and something to set off");
            require(!spell.flags.has(SpellFlag.channelled) || row.targets.shape == Shape.target && row.kind == EffectKind.applyAura && spell.durationMs && !spell.castMs
                && (spell.castBreaks.has(CastBreak.move) || spell.flags.has(SpellFlag.facesTarget)) && spell.globalCooldownMs,
                where ~ "a held spell is only an aura on one enemy, with a duration, and ends with a step or a look away");
            require(!spell.flags.has(SpellFlag.endsWhenTouched) || row.targets.shape == Shape.caster, where ~ "endsWhenTouched is for the caster's own aura");
            require(row.kind != EffectKind.none, where ~ "needs a kind");
            require((row.kind == EffectKind.applyAura) == (row.aura != AuraKind.none),
                where ~ "applyAura, and only that, needs an aura");
            require(row.targets.shape != Shape.circle && row.targets.shape != Shape.allies || row.targets.radius > 0, where ~ "a circle needs a radius");
            require(!helps(row.spell) || !isHarmful(row.spell), where ~ "a spell is for a friend or for an enemy");
            require(!row.divided || row.targets.shape == Shape.allies && row.kind == EffectKind.heal, where ~ "only healing for all allies can be shared");
            require(row.kind != EffectKind.dispel && row.aura != AuraKind.healWhenHit && row.aura != AuraKind.savesFromDeath || row.targets.shape == Shape.ally,
                where ~ "wards, rescue and cleansing are for a friend");
            require(row.aura != AuraKind.leech || row.targets.shape == Shape.target, where ~ "leech lies on an enemy");
            require(row.aura != AuraKind.stores || row.min > 0 && row.triggerSpell && this.spell(row.triggerSpell).maxStacks > 1 && effectsOf(row.triggerSpell).length == 1
                && effectsOf(row.triggerSpell)[0].min > 0, where ~ "stores fills the stacks of an aura with one amount");
            require(!row.grows || row.aura == AuraKind.periodicDamage, where ~ "only ticks of damage grow");
            require(row.aura == AuraKind.counter ? row.targets.shape == Shape.caster && row.triggerSpell && !isHarmful(row.triggerSpell)
                && spell.durationMs && effectsOf(row.spell).length == 1 : !row.sendsBack, where ~ "a counter is alone on the caster, ends by itself and gives something");
            require(!row.frontOnly || row.aura == AuraKind.absorb, where ~ "only a shield has a front");
            require(row.aura != AuraKind.absorb || !row.triggerSpell || isHarmful(row.triggerSpell) && !displacement(row.triggerSpell) && !forcesTarget(row.triggerSpell),
                where ~ "a shield strikes back with something for one enemy");
            require((row.aura != AuraKind.mark && row.aura != AuraKind.silence) || row.targets.shape == Shape.target, where ~ "marks and silence are for one enemy");
            require(row.kind != EffectKind.moveShield || row.targets.shape == Shape.ally && row.triggerSpell && row.affects.length
                && spell.flags.has(SpellFlag.othersOnly) && row.min >= 0 && !isHarmful(row.triggerSpell)
                && effectsOf(row.triggerSpell).canFind!(e => e.aura == AuraKind.absorb), where ~ "moveShield gives another unit the aura of triggerSpell");
            require(row.targets.innerRadius >= 0 && (!row.targets.innerRadius || row.targets.innerRadius < row.targets.radius),
                where ~ "an inner radius lies inside the circle");
            const triggers = row.aura == AuraKind.periodicTrigger;
            require(!triggers || row.triggerSpell && row.periodMs > 0 && row.targets.shape == Shape.caster,
                where ~ "periodicTrigger sits on the caster and needs a spell and a period");
            require(!row.onceEach || triggers, where ~ "onceEach is for periodicTrigger");
            const ties = row.aura == AuraKind.tether;
            const bites = row.aura == AuraKind.eats;
            require(!bites || row.snapsAt > spell.range && row.triggerSpell && row.targets.shape == Shape.target && spell.durationMs, where ~ "eats sits on an enemy, ends by itself and feeds its caster");
            require(bites || ties ? bites || row.snapsAt > spell.range && (row.triggerSpell && row.targets.shape == Shape.target || !row.triggerSpell && row.targets.shape == Shape.ally) && spell.durationMs : !row.snapsAt,
                where ~ "a tether snaps beyond its range, ends by itself and sets something off");
            if (row.triggerSpell)
            {
                require(triggers || ties || bites || row.aura == AuraKind.absorb || row.aura == AuraKind.counter || row.aura == AuraKind.stores || row.kind == EffectKind.moveShield || row.kind == EffectKind.spendAura || row.direction == DisplaceDirection.awayFromCaster, where ~ "nothing sets off triggerSpell");
                // What is set off sets off nothing more, so nothing can go on for ever. A shield ends when it is used up.
                require(!displacement(row.triggerSpell) && !forcesTarget(row.triggerSpell) && (!this.spell(row.triggerSpell).tags.length || row.aura == AuraKind.absorb)
                    && !effectsOf(row.triggerSpell).canFind!(e => e.triggerSpell || !triggers && e.kind == EffectKind.pull || e.kind == EffectKind.knockBack),
                    where ~ "triggerSpell must end there");
            }
            require(row.aura != AuraKind.periodicDamage && row.aura != AuraKind.periodicHeal || row.periodMs > 0 && spell.durationMs >= row.periodMs,
                where ~ "needs a period no longer than the duration");
            const modifier = row.aura == AuraKind.modifierFlat || row.aura == AuraKind.modifierPercent;
            require((modifier || row.kind == EffectKind.resetCooldown || row.kind == EffectKind.moveShield || row.kind == EffectKind.spendAura || row.aura == AuraKind.treatsFrozen || row.aura == AuraKind.uninterrupted || row.aura == AuraKind.stores || row.aura == AuraKind.forbids) == (row.affects.length > 0)
                || modifier && row.property == SpellProperty.cooldown, where ~ "modifiers, resetCooldown, moveShield, spendAura, treatsFrozen, uninterrupted and forbids need affects");
            require(!row.atMaxStacks || spell.maxStacks > 1 && (modifier || row.kind == EffectKind.resetCooldown),
                where ~ "atMaxStacks needs a stacking modifier or resetCooldown");
            require(row.kind != EffectKind.restoreUse || procsOf(row.spell).canFind!(p => p.on.has(ProcOn.periodic)),
                where ~ "restoreUse needs a periodic proc");
            require(row.aura != AuraKind.treatsFrozen || spell.charges > 0, where ~ "treatsFrozen needs charges");
            require(row.targets.shape != Shape.caster || row.aura != AuraKind.stun && !(row.aura == AuraKind.modDamageTakenPercent && row.max > 0)
                || spell.flags.has(SpellFlag.cannotCancel) || effectsOf(row.spell).canFind!(e => e.aura == AuraKind.schoolImmunity),
                where ~ "what harms the caster and does not protect it needs cannotCancel");
            require(row.against == TargetState.any || modifier
                && (row.property == SpellProperty.damage || row.property == SpellProperty.critChance),
                where ~ "only modifiers of damage and critChance can ask about the target");
        }
        foreach (i, ref row; tables.zones)
        {
            const spell = this.spell(row.spell);
            const where = text("spell_zones of spell ", row.spell.value, ": ");
            const casts = row.start == ZoneStart.beforeLaunch;
            require(row.shape == ZoneShape.circle ? row.radius > 0 && !row.length && !row.width : !row.radius && row.length > 0 && row.width > 0,
                where ~ "a circle needs a radius, and a line a length and a width");
            const stays = row.start == ZoneStart.launched;
            require(stays ? (row.shape == ZoneShape.circle ? row.count == 1 || row.count && row.touchSpell : row.count && row.endSpell && row.place == ZonePlace.target && !row.hides && !row.enemySpell
                    && !row.litSpell && !row.crossSpell && !row.useSpell && !row.bound && !row.softens && !row.pullSpeed && !row.pushSpeed && !row.returns)
                && (row.touchSpell ? row.away > 0 && !row.returns && row.shape == ZoneShape.circle : !row.away) && row.durationMs && (!row.restMs || row.returns && row.restMs < row.durationMs) && !row.leadMs && !row.ownerSpell
                && (row.place == ZonePlace.caster || needsTarget(row.spell)) && (row.enemySpell ? row.periodMs > 0 : !row.periodMs) && (row.litBy.length > 0) == (row.litSpell.value > 0)
                && (row.hides || row.enemySpell || row.endSpell || row.crossSpell || row.useSpell || row.touchSpell || row.luck || row.bound || row.softens || row.returns) && row.returns >= 0 && (!row.returns || row.place == ZonePlace.caster) && row.softens >= 0 && row.softens <= 100 && (!row.pullSpeed || row.endSpell && row.pullSpeed > 0) &&
                (row.pushSpeed > 0) == (row.pushYards > 0) && (!row.pushSpeed || row.endSpell && !row.pullSpeed) : row.place == ZonePlace.caster && !row.hides && !row.enemySpell && !row.periodMs && !row.litBy.length && !row.litSpell
                    && !row.endSpell && !row.crossSpell && !row.useSpell && !row.bound && !row.pullSpeed && !row.pushSpeed && !row.pushYards && !row.softens && !row.returns && !row.touchSpell && !row.luck,
                where ~ "launched is a circle that stays, or lines that strike at their end. Only that hides, touches enemies, can be lit and brings back");
            require(row.luck >= 0 && row.luck <= 100 && (row.luck > 0) == (row.luckSpell.value > 0) && (!row.luck || !effectsOf(row.luckSpell).canFind!(e => e.targets.shape != Shape.caster)),
                where ~ "luck needs a chance and something for its owner");
            foreach (set; [row.enemySpell, row.litSpell, row.touchSpell])
                require(!set || !displacement(set) && !this.spell(set).tags.length && !effectsOf(set).canFind!(e => e.targets.shape != Shape.target || e.triggerSpell),
                    where ~ "what a place sets off is for one enemy, and sets off nothing more");
            foreach (set; [row.endSpell, row.crossSpell, row.useSpell])
                require(!set || !displacement(set) && !forcesTarget(set) && !effectsOf(set).canFind!(e => e.targets.shape != Shape.target || e.triggerSpell),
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
        foreach (ref row; tables.effects)
            require(row.direction != DisplaceDirection.throughTarget || pathOf(row.spell), text("spell ", row.spell.value, " needs a row in spell_paths"));
        foreach (ref row; tables.procs)
        {
            const where = text("spell_procs of spell ", row.spell.value, ": ");
            require(!displacement(row.trigger) && !forcesTarget(row.trigger)
                && !effectsOf(row.trigger).canFind!(e => e.kind == EffectKind.pull || e.kind == EffectKind.knockBack || e.triggerSpell), where ~ "travel cannot be triggered");
            const hands = row.on.has(ProcOn.mainHand) || row.on.has(ProcOn.offHand);
            if (row.on.has(ProcOn.periodic))
                require(spell(row.trigger).maxUses && effectsOf(row.spell).canFind!(e => e.kind == EffectKind.restoreUse)
                    && effectsOf(row.spell).canFind!(e => e.aura == AuraKind.periodicDamage),
                    where ~ "periodic needs a tick, restoreUse and a spell with stored uses");
            require(!row.on.has(ProcOn.broken) || !effectsOf(row.trigger).canFind!(e => e.targets.shape != Shape.caster),
                where ~ "a broken shield sets off only what its owner gets");
            require(!row.requiresAura || row.on.has(ProcOn.spell), where ~ "requiresAura needs on = spell");
            require(!row.on.has(ProcOn.expired) || (!isHarmful(row.trigger) || isHarmful(row.spell)) && spell(row.spell).durationMs, where ~ "what runs out leaves something on its own unit");
            require(!row.on.has(ProcOn.full) || spell(row.spell).maxStacks > 1 && !spell(row.trigger).tags.length && row.chance == 100, where ~ "full needs stacks, and sets off something without tags");
            require(hands || row.on.has(ProcOn.full) || row.on.has(ProcOn.expired) || row.on.has(ProcOn.periodic) || row.on.has(ProcOn.spell) || row.on.has(ProcOn.broken), where ~ "needs on");
            require((row.on.has(ProcOn.spell) || row.on.has(ProcOn.broken)) == (row.tags.length > 0), where ~ "on = spell or broken, and only that, needs tags");
            require(row.perMinute == 0 || hands && !row.on.has(ProcOn.spell), where ~ "perMinute is for weapons");
            require(!row.fromTriggered || spell(row.trigger).tags.length == 0,
                where ~ "what a triggered spell triggers may have no tags, or it could go on for ever");
        }
        foreach (ref row; tables.talents)
            require(isPassive(row.spell) && (row.laterMs > 0) == (row.laterSpell.value > 0) && (!row.laterSpell || isPassive(row.laterSpell)) && talentRow(row.row).id && !tables.classSpells.canFind!(known => known.spell == row.spell),
                text("talent ", row.id.value, " needs a passive spell that nobody has already"));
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
