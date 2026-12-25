/// The messages about forging: one of each for the shared tests, and their bytes.
module engine.protocol.test.forge;

import engine.protocol;
import engine.protocol.test.wire : golden;
import std.typecons : tuple;

private enum rain = DesignRow(1, 2, 4, 6, 8, "Öga");

/// In the order of ForgeMessages.
auto forgeSamples() pure @safe
{
    return tuple(Forge(1, rain), Remake(2, 9_000_000_000, rain), Melt(3, 7), OfferForge(4, "Åsa", rain), ForgeKnown([1, 3]), ForgeOffer(5, rain));
}

@safe pure unittest // Opcodes and bytes, written down by hand. Ö is 0xC3 0x96
{
    static assert(Opcode.forge == 140 && Opcode.remake == 141 && Opcode.melt == 142 && Opcode.offerForge == 143 && Opcode.forgeKnown == 144 && Opcode.forgeOffer == 145);
    enum ubyte[] design = [1, 0, 0, 0, 2, 0, 0, 0, 4, 0, 0, 0, 6, 0, 0, 0, 8, 0, 0, 0, 4, 0xC3, 0x96, 'g', 'a'];
    golden(Forge(0x1234, rain), cast(ubyte[]) [0x34, 0x12, 0, 0] ~ design);
    golden(Remake(1, 0x0102_0304_0506_0708UL, rain), cast(ubyte[]) [1, 0, 0, 0, 8, 7, 6, 5, 4, 3, 2, 1] ~ design);
    golden(Melt(1, 7), [1, 0, 0, 0, 7, 0, 0, 0, 0, 0, 0, 0]);
    golden(OfferForge(1, "Bo", rain), cast(ubyte[]) [1, 0, 0, 0, 2, 'B', 'o'] ~ design);
    golden(ForgeKnown([1, 3]), [2, 1, 0, 0, 0, 3, 0, 0, 0]);
    golden(ForgeOffer(5, rain), cast(ubyte[]) [5, 0, 0, 0] ~ design);
    golden(Belongings([ItemRow(7, 17, 1, Spot(Box.backpack, 1))], 0, [ForgedRow(7, rain, "Bo", true)]), cast(ubyte[])
        [1, 7, 0, 0, 0, 0, 0, 0, 0, 17, 0, 0, 0, 1, 0, 3, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 7, 0, 0, 0, 0, 0, 0, 0] ~ design ~ cast(ubyte[]) [2, 'B', 'o', 1]);
    // the number, five choices and a name of 24 letters. Then the number of the piece, the maker and whether it is black
    static assert(messageInfoFor!Forge.maxBodyBytes == 4 + 20 + 49);
    static assert(messageInfoFor!Belongings.maxBodyBytes == 1 + 255 * 36 + 2 + 1 + mostForged * (8 + 69 + 25 + 1));
}
