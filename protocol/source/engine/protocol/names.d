/// How a character may be called: WoW's rule, checked by the client before it asks and by the server in any case.
module engine.protocol.names;

import std.uni : NFC, normalize, toLower, toUpper;

/// WoW's, in letters.
enum shortestName = 2, longestName = 12;

enum NameFault { none, length, letters, thrice }

/// The first letter large and the others small, however it was typed.
string tidyName(string typed) @safe
{
    import std.conv : to;

    auto letters = typed.normalize!NFC.to!dstring.dup;
    foreach (i, ref letter; letters)
        letter = i ? letter.toLower : letter.toUpper;
    return letters.to!string;
}

/// Of a tidy one.
NameFault faultOf(string name) @safe
{
    import std.algorithm : all;
    import std.conv : to;

    const letters = name.to!dstring;
    if (letters.length < shortestName || letters.length > longestName)
        return NameFault.length;
    if (!letters.all!isLetter)
        return NameFault.letters;
    foreach (i; 2 .. letters.length)
        if (letters[i] == letters[i - 1] && letters[i].toLower == letters[i - 2].toLower)
            return NameFault.thrice;
    return NameFault.none;
}

/// WoW allows one alphabet for each realm. Ours is the Latin one with the letters of western Europe, which the game's fonts can draw.
bool isLetter(dchar letter) pure @safe
{
    return letter >= 'A' && letter <= 'Z' || letter >= 'a' && letter <= 'z'
        || letter >= 0xC0 && letter <= 0xFE && letter != 0xD7 && letter != 0xF7 && letter != 0xDF;
}

unittest
{
    foreach (typed, tidy; ["erna": "Erna", "BO": "Bo", "åsa": "Åsa", "öÖen": "Ööen", "a\xCC\x8Asa": "Åsa"])
        assert(tidyName(typed) == tidy && faultOf(tidy) == NameFault.none, tidy);
    assert(faultOf("Abcdefghijkl") == NameFault.none && faultOf("Abcdefghijklm") == NameFault.length && faultOf("A") == NameFault.length && faultOf("") == NameFault.length);
    assert(faultOf("Åäöåäöåäöåäö") == NameFault.none);
    foreach (bad; ["Er na", "Erna1", "Er-na", "Erna\0", "Эрна", "Ernа", "Er×na", "Straße"])       // the sixth has a Russian letter in it
        assert(faultOf(bad) == NameFault.letters, bad);
    assert(faultOf("Aaron") == NameFault.none && faultOf("Aaaron") == NameFault.thrice && faultOf("Annna") == NameFault.thrice);
}
