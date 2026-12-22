/// How a number is written on the screen.
module engine.client.figures;

import std.format : format;

/// Ours, WoW 3.3.5a writes none: a comma between the thousands, because our numbers are large.
string figure(long number) @safe
{
    return format!"%,d"(number);
}

unittest
{
    assert(figure(0) == "0" && figure(999) == "999" && figure(45_000) == "45,000" && figure(-1_234_567) == "-1,234,567");
}
