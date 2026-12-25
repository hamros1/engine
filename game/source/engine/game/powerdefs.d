/// The records of the powers that units pay with: how much of each, how it comes back, and what so much of it does.
module engine.game.powerdefs;

import engine.core.table : Key, Numbered, Optional, Ref, Table;
import engine.game.defs : ClassDef, ClassId, Power, SpellDef, SpellId;

@Table("power_gains") struct PowerGainDef
{
    @Key @Numbered uint id;
    @Ref!ClassDef ClassId class_;
    Power power;
    ubyte dealt, taken;         /// points per full bar of health
    ubyte healed;               /// the same for health given back to anybody of one's own side
    ubyte absorbed;             /// the same for what the unit's own shields take
    ubyte atStart;              /// points in the pool when the round begins
}

@Table("powers") struct PowerDef
{
    @Key uint id;
    Power power;
    uint maximum;               /// 0: the stat maxMana
    float perSecond = 0;
    uint pointMs;               /// ours, instead of perSecond: one whole point comes back this often
    float spiritFactor = 0;     /// per second: this times spirit times the root of intellect
    uint pauseAfterSpendMs;     /// the part from spirit stops for this long after spending
    bool startsEmpty;           /// ours
    Flows flows;                /// ours: what the stat powerBonus makes faster
}

enum Flows : ubyte { never, gained, cooling }

/// Ours. From so much of a class's power on, its unit has the aura of a spell. Only the highest step that is reached counts.
align(8) @Table("power_steps") struct PowerStepDef
{
    @Key @Numbered uint id;
    @Optional @Ref!ClassDef ClassId class_;     /// only for this class, which then has none of the others
    Power power;
    uint from;
    bool fromWounds;            /// only while more of the power came from lost health than from abilities, see woundsFeed
    @Ref!SpellDef SpellId spell;
    bool empties;               /// it goes off once instead, and the power is gone
}
