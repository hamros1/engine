/// What the program says of the player's own files. A friend may send it to us, so it names the file and what is wrong, and never quotes what is written there.
module engine.apps.studio.gamelog;

import engine.platform.files : localSetting;
import std.algorithm : findSplit;
import std.conv : text;
import std.stdio : stderr;

/// One of the player's own files. One that is damaged costs only itself.
package void own(string name, scope void delegate(string) take)
{
    try
        take(localSetting(".", name));
    catch (Exception problem)
        stderr.writeln(notUsed(name, problem));
}

private string notUsed(string name, const Exception problem) =>
    text("local/", name, ".txt is not used: ", typeid(problem).name);

/// wrong: as Bindings.load gives it, with our name of the command first and then the player's words.
package string keyNotUsed(string wrong) =>
    text("local/keys.txt: a key of ", wrong.findSplit(":")[0], " cannot be used, or is taken");

unittest
{
    import std.conv : ConvException, to;
    import std.exception : collectException;

    const problem = collectException!ConvException("Anna's macro".to!int);
    assert(notUsed("macros", problem) == "local/macros.txt is not used: std.conv.ConvException");
    assert(keyNotUsed("slot1: Anna's key cannot be used") == "local/keys.txt: a key of slot1 cannot be used, or is taken");
}
