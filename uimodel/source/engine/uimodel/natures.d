/// What the window of the natures is told. Ours.
module engine.uimodel.natures;

enum corners = 6;

/// Where one stands in the hexagon: at one corner, or leaning to a neighbour of it. None is -1.
struct Stand
{
    int whole = -1, leaning = -1;
}

struct NatureView
{
    bool there;                 /// this world has natures
    bool inMatch;               /// then a new one counts from the next match
    uint[corners] spells;
    string[corners] titles, pictures;
    string[2][corners] gains, prices;       /// of the whole one and of the half
    Stand chosen;               /// what one has asked for last, and else what one has
}
