/// What the window of the spirits and their vow is told. Ours.
module engine.uimodel.spirits;

/// How many can be worn: one for each place on the body that has a socket.
enum sockets = 6;

enum CardKind : ubyte { attack, defence, control, movement, borrowed, vow }

/// A spirit or a vow that one can choose.
struct SpiritCard
{
    uint talent, spell;
    CardKind kind;
    string title, picture, gain, price;
    string brief;               /// of a vow: what it asks for, in a few words
    string noUse;               /// why it can do nothing for this spec, or nothing
    int cost;                   /// of a spirit
}

/// A whole choice that is ready to take.
struct ReadyMade
{
    string title;
    uint[] talents;
}

/// Two that fit together. What comes of it has no name before it has worked.
struct Pair
{
    uint first, second;
    string title;
}

struct SpiritView
{
    bool there;                 /// this world has spirits
    bool inMatch;               /// then a new choice counts from the next match
    bool bothGrounds;           /// somebody keeps a choice for matches and one for missions
    ubyte here;                 /// the ground that one is on: 0 for matches, 1 for missions
    uint refusals;              /// how often the server has refused a choice
    ubyte refusal;              /// why it did the last time, see engine.game.spirits
    const(SpiritCard)[] cards;
    const(ReadyMade)[] ready;
    const(Pair)[] pairs;
    const(uint)[][2] kept;      /// the whole choice for each ground, with the nature in it
}

/// How a choice stands.
struct Standing
{
    int points, spent;
    ubyte failure;              /// why it cannot be worn, see engine.game.spirits, or 0
}
