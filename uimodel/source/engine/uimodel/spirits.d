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
    int cost;                   /// of a spirit
}

struct SpiritView
{
    bool there;                 /// this world has spirits
    bool inMatch;               /// then a new choice counts from the next match
    bool bothGrounds;           /// somebody keeps a choice for matches and one for missions
    ubyte here;                 /// the ground that one is on: 0 for matches, 1 for missions
    bool[2] closed;             /// nothing is open there before one has earned it
    const(SpiritCard)[] cards;
    const(uint)[][2] kept;      /// the whole choice for each ground, with the nature in it
}

/// How a choice stands.
struct Standing
{
    int points, spent;
    ubyte failure;              /// why it cannot be worn, see engine.game.spirits, or 0
}
