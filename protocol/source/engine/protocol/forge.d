/// Forging a piece of one's own. PLANS.md, section 70.
module engine.protocol.forge;

import engine.protocol.names : isLetter;

/// What a forged piece may be called: the letters of names of characters, with single spaces between words. Asked by the client first, and by the server in any case.
bool isPieceName(string name, uint fewestLetters, uint longest) pure @safe
{
    import std.utf : byDchar;

    uint letters, all;
    dchar before = ' ', second = ' ';
    foreach (letter; name.byDchar)
    {
        if (letter == ' ' ? before == ' ' : !letter.isLetter || letter == before && letter == second)
            return false;
        letters += letter != ' ';
        all++;
        second = before;
        before = letter;
    }
    return before != ' ' && letters >= fewestLetters && all <= longest;
}

unittest
{
    foreach (good; ["Öga", "Night Rain", "The Coat of a Quiet Wolf", "all small"])     // the third has 24 with its spaces
        assert(good.isPieceName(3, 24), good);
    foreach (bad; ["", "Ab", "A b", "The Coat of a Quiet Wolfs", " Rain", "Rain ", "Night  Rain", "Rain1", "Ra\nin", "Raaain", "Дождь"])
        assert(!bad.isPieceName(3, 24), bad);
}
