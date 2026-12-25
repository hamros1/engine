/// The records of how a computer plays a class, and of what it does when.
module engine.game.practicedefs;

import engine.core.table : Key, Numbered, Ref, Table;
import engine.game.defs : ClassDef, ClassId, SpellDef, SpellId;

@Table("practice") struct PracticeDef
{
    @Key uint id;
    @Ref!ClassDef ClassId class_;
    ushort reactMs;                 /// this late it knows what the enemy and its own health do
    ubyte hurtPercent;              /// of its health, and below
    ubyte slowPercent;              /// so much slower, and above, it may use an escape. It always may out of a root
    ubyte feintPercent;
    ubyte cancelFromPercent;
    ubyte cancelToPercent;
    bool heals;                      /// comes only to a side where somebody fights already, and only one of them
}

/// Ready: whenever it can. The others also wait for what they name.
enum When : ubyte { ready, enemyCasts, enemyClose, enemyFar, hurt, stunned, slowed, hot,
    full,                           /// no more of its power fits in, and the enemy is within reach of the move
    enemyOpen,                      /// the enemy is stunned or thrown, so a great blow counts for more
    primed,                         /// what the move spends is on the enemy
    friendHurt, friendInDanger,     /// oneself too, if the spell allows that
    changed, lit,                   /// its button is another form now, or one that is there for one use
    betweenSetups,                  /// its own next stun is further away than this move takes to be ready again
    inCombo }                       /// one after the other in their order, once all moves with this are ready and paid for. See practicecombo.d

@Table("practice_moves") struct PracticeMoveDef
{
    @Key @Numbered uint id;
    @Ref!PracticeDef uint practice;
    ubyte order;                    /// the lowest that fits is used
    @Ref!SpellDef SpellId spell;
    When when;
}
