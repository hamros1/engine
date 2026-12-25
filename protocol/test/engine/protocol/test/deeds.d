/// The messages about deeds: one of each for the shared tests, and their bytes.
module engine.protocol.test.deeds;

import engine.protocol;
import engine.protocol.test.wire : golden;
import std.typecons : tuple;

/// In the order of DeedMessages.
auto deedSamples() pure @safe
{
    return tuple(
        ChooseForm(2, 3),
        FormsKnown([FormRow(2, 1, true, true, false, 4), FormRow(2, 3, true, true, true, 7, 271_500, 2)],
            [TitleRow(1, 2, 3, 2, [VowRow(80, 0), VowRow(81, 1)]), TitleRow(4, 2, 1)], [Deed(DeedKind.shadow, 1), Deed(DeedKind.sign, 1)]),
        FormWon(2, 3, true, 271_500, 6, 2, true, true, [80], [Deed(DeedKind.shadow, 1), Deed(DeedKind.item, 9)]),
        Deeds(28, 7, 1, 80, 2, 3, 2, 2, 3),
        ChooseDeeds(1, 80, 2, 3),
        BuyWithMarks(7, 2),
        FirstWins([FirstRow(2, 3, [FirstName("Åsa"), FirstName("Bo")], "Bo", 271_500), FirstRow(2, 2)], [DeedShare(Deed(DeedKind.title, 1), 34)])
    );
}

@safe pure unittest // Opcodes and bytes, written down by hand. 271,500 is 0x0004248C
{
    static assert(Opcode.chooseForm == 100 && Opcode.formsKnown == 101 && Opcode.formWon == 102 && Opcode.deeds == 103 && Opcode.chooseDeeds == 104
        && Opcode.buyWithMarks == 105 && Opcode.firstWins == 106);
    golden(ChooseForm(2, 3), [2, 0, 0, 0, 3]);
    golden(FormsKnown([FormRow(2, 3, true, true, true, 0x1234, 271_500, 2)], [TitleRow(1, 2, 3, 2, [VowRow(80, 1)])], [Deed(DeedKind.shadow, 1)]), [
        1, 2, 0, 0, 0, 3, 1, 1, 1, 0x34, 0x12, 0x8C, 0x24, 4, 0, 2,
        1, 1, 0, 0, 0, 2, 0, 0, 0, 3, 2, 1, 80, 0, 0, 0, 1,
        1, 3, 1, 0, 0, 0
    ]);
    golden(FormWon(2, 3, true, 271_500, 6, 2, false, true, [80], [Deed(DeedKind.item, 9)]), [
        2, 0, 0, 0, 3, 1, 0x8C, 0x24, 4, 0, 6, 0, 2, 0, 0, 1, 1, 80, 0, 0, 0, 1, 5, 9, 0, 0, 0
    ]);
    golden(Deeds(3, 0x1234, 1, 80, 2, 3, 1, 5, 4), [3, 0, 0, 0, 0x34, 0x12, 1, 0, 0, 0, 80, 0, 0, 0, 2, 0, 0, 0, 3, 1, 5, 0, 0, 0, 4, 0, 0, 0]);
    golden(ChooseDeeds(1, 80, 0, 4), [1, 0, 0, 0, 80, 0, 0, 0, 0, 0, 0, 0, 4, 0, 0, 0]);
    golden(BuyWithMarks(0x1234, 2), [0x34, 0x12, 2, 0, 0, 0]);
    golden(FirstWins([FirstRow(2, 3, [FirstName("Bo")], "Bo", 271_500)], [DeedShare(Deed(DeedKind.title, 1), 1000)]), [
        1, 2, 0, 0, 0, 3, 1, 2, 'B', 'o', 2, 'B', 'o', 0x8C, 0x24, 4, 0,
        1, 1, 1, 0, 0, 0, 0xE8, 3
    ]);
    golden(Question(7, QuestionKind.journey, "Bo", 20, 1, 3), [7, 0, 0, 0, 2, 2, 'B', 'o', 20, 1, 0, 0, 0, 3]);
    golden(MissionState(3, 1, 4, MissionOutcome.won, MissionLoss.none, 0, null, 2), [3, 0, 0, 0, 1, 0, 0, 0, 4, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 2]);
}

@safe pure unittest // The largest that each can be, from its layout
{
    static assert(messageInfoFor!FormsKnown.maxBodyBytes == 1 + 48 * 15 + 1 + 48 * (10 + 1 + 8 * 5) + 1 + 96 * 5);
    static assert(messageInfoFor!FormWon.maxBodyBytes == 16 + 1 + 8 * 4 + 1 + 16 * 5);
    static assert(messageInfoFor!Deeds.maxBodyBytes == 28);
    static assert(messageInfoFor!FirstWins.maxBodyBytes == 1 + 48 * (5 + 1 + 5 * 25 + 25 + 4) + 1 + 96 * 7);
}
