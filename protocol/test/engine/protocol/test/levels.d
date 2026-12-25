/// The messages about levels: one of each for the shared tests, and their bytes.
module engine.protocol.test.levels;

import engine.protocol;
import engine.protocol.test.wire : golden;
import std.typecons : tuple;

/// In the order of LevelMessages.
auto levelSamples() pure @safe
{
    return tuple(
        Progress(11, LevelRow(7, 1240, 2000), 100),
        ExperienceGained(11, true, 400, Lessened.none, [MoreRow(More.rested, 100), MoreRow(More.rival, 40)], LevelRow(7, 1800, 2000), LevelRow(8, 340, 2000))
    );
}

@safe pure unittest // Opcodes and bytes, written down by hand. 2000 is 0x07D0, 400 is 0x0190, 340 is 0x0154
{
    static assert(Opcode.progress == 135 && Opcode.experienceGained == 136);
    golden(Progress(11, LevelRow(7, 400, 2000), 100), [11, 0, 0, 0, 7, 0x90, 1, 0, 0, 0xD0, 7, 0, 0, 100, 0, 0, 0]);
    golden(ExperienceGained(11, true, 400, Lessened.samePeople, [MoreRow(More.rival, 40)], LevelRow(7, 2, 2000), LevelRow(30)), [
        11, 0, 0, 0, 1, 0x90, 1, 0, 0, 2, 1, 3, 40, 0, 0, 0, 7, 2, 0, 0, 0, 0xD0, 7, 0, 0, 30, 0, 0, 0, 0, 0, 0, 0, 0
    ]);
    static assert(messageInfoFor!ExperienceGained.maxBodyBytes == 10 + 1 + 4 * 5 + 2 * 9);
}
