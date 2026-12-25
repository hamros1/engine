module engine.protocol.test.wire;

import engine.core.bytes : ByteWriter, WireException;
import engine.core.flags : Flags;
import engine.core.placing : NumberedPiece, Piece, Placing;
import engine.core.random : Random;
import engine.core.table : MaxLength;
import engine.protocol;
import engine.protocol.test.deeds : deedSamples;
import engine.protocol.test.forge : forgeSamples;
import engine.protocol.test.levels : levelSamples;
import std.exception : assertThrown;
import std.typecons : tuple;

private enum aPiece = Piece(5, Placing([250, -100, 75], [0, 0, 13_572], 150), 11, true);

private void verify(T)(T message) pure @safe
{
    ByteWriter writer;
    encode(writer, message);
    const body_ = writer.bytes;
    assert(decode!T(body_) == message, T.stringof);
    foreach (length; 0 .. body_.length)
        assertThrown!WireException(decode!T(body_[0 .. length]));
    assertThrown!WireException(decode!T(body_ ~ ubyte(0)));
}

@safe pure unittest // Every message round trips and refuses all shorter prefixes and a trailing byte.
{
    auto samples = tuple(
        Hello(protocolHash, 1, [ubyte(2), 3]),
        Refused(cast(ubyte) RefusedReason.wrongProtocol, 30),
        Welcome(11, 12, 60),
        Ping(5, 6),
        Pong(5, 6, 12),
        Goodbye(GoodbyeReason.leaving),
        MoveInput(10, 9, [Input(Flags!MoveButton(MoveButton.forward, MoveButton.jump), 0x4000, -12)]),
        CastSpell(13, 116, 22, 14),
        StopCasting(13),
        SetAttack(22),
        CancelAura(116),
        SetTarget(22),
        EnterArea(14, 559, 17, 18, 19, [1.0f, 2.0f, 3.0f], 20, 2),
        SpawnUnit(14, 22, UnitKind.player, 23, 0, 1, 80, "blå", [5.0f, 6.0f, 7.0f],
            0x4000, 100, 120, PowerKind.energy, 20, 100, Flags!MoverFlag(MoverFlag.alive, MoverFlag.inAir),
            [AuraState(1, 116, 19, 2, 1_000, 2_000, 300, 40)]),
        RemoveUnit(15, 22, RemoveReason.hidden),
        Snapshot(15, 10, Self([5.0f, 6.0f, 7.0f], [0.0f, 1.0f, 0.0f], 0.5f, 0.75f,
            Flags!MoverFlag(MoverFlag.alive, MoverFlag.held)),
            [Mover(22, [128, 160, 192], 0x4000, Flags!MoverFlag(MoverFlag.inAir, MoverFlag.alive))]),
        Vitals(16, 22, 90, 15, 2, 75, 1_500),
        CastStarted(16, 22, 116, 19, 1_500, 250),
        CastEnded(17, 22, 116, 19, CastEnd.interrupted, 19),
        CastAnswer(17, 13, 116, CastResult.outOfRange, 0, 1_500),
        CombatHit(18, 19, 22, 116, 16, HitOutcome.critical, Flags!HitFlag(HitFlag.triggered), 17, 4, 0),
        AuraChanged(18, 22, 1, AuraChange.applied, 116, 19, 2, 1_000, 2_000, 300, 40),
        MatchState(19, MatchPhase.waiting, 200, 255, [ushort(0), 2], 7_983, 2, [ubyte(1), 0], 498),
        CastDelayed(20, 22, 500),
        Cooldowns(20, [Cooldown(116, 8_000), Cooldown(120, 0, 2, 3000)], 1216),
        AreaReady(17), JumpResult(331, 1, 235, 239, JumpResultKind.started),
        TravelPoint(7, 1, Mover(1), [TravelStart(5, 9)]),
        ForcedOwner(7, 1, 9, 1, 8, Self([5f, 6f, 0f], [0f, 0f, 0f], 1f, 1f,
            Flags!MoverFlag(MoverFlag.alive, MoverFlag.travelling, MoverFlag.forced), 0, 0, [TravelState(1, 0, [30f, 0f], 10f, 9, 12f, 0.5f)])),
        ZoneAppeared(21, 3, 1, 22, 1, [5f, 6f, 0f], 0x4000, [7f, 8f, 0f], 900, 1_000),
        ZoneGone(22, 3, 19),
        ChooseTalent(5),
        Talents(23, 22, [2, 4], [5], [4]),
        ControlState(24, 22, [Diminished(1, 2, 14_990)], 57, 16, 3000),
        OpenCooldowns(24, 22, [Cooldown(55, 9000, 1, 0)]),
        SeekMatch(true, 1, 3, true),
        Talk(7), TalkPage(25, 7, 0, 3, [1, 2]),
        Characters([CharacterRow("Åsa", 8, 12)]),
        CreateCharacter(3, "åsa", 8),
        CharacterAnswer(3, CharacterResult.nameTaken),
        PlayCharacter(4, 8),
        Speak(SpeakKind.whisper, "Åsa", "är du där?"), Spoken(SpokenKind.say, 7, "Åsa", "ja"),
        Relate(Wish.ask, "Åsa"), Report("Bo"),
        Relations([Relation("Åsa", RelationKind.friend, true, 8, 2), Relation("Bo", RelationKind.ignored)]),
        RelationChanged(Relation("Bo")), SocialNotice(SocialResult.notPlaying, "Bo"),
        PartyWish(PartyAct.invite, "Åsa"), AnswerQuestion(7, true), Question(7, QuestionKind.journey, "Bo", 20, 1), QuestionGone(7),
        PartyState(1, 0, [PartyMember("Bo", 8, true), PartyMember("Åsa", 3)]), PartyNews([MemberNews(1, 2, 7, 128, true)]), SeekState(true, 2, 1, 5, true, 3, 10),
        PlaceList([PlaceRow(1, PlaceState.notTaken)]), ChoosePlace(1), LeaveArea(17),
        MissionState(26, 1, 3, MissionOutcome.lost, MissionLoss.goal, 7, [GoalNews(3, 1, 2)]), Rewarded(1, 2), UnitLooks(26, 7, [1, 2], [50_398_724], 3), Attention(26, 7, 1),
        Challenge("Åsa"), WatchedMoves(27, [Mover(1001, [128, 160, 192], 0x4000, Flags!MoverFlag(MoverFlag.alive))]),
        Ratings(true, [RatingRow(2, 1662, 1500, 1, 1)]),
        PointState(28, [1f, 2f, 0f], 1, 0, 128, [ubyte(40), 99]), Returning(28, 9_500, 8, true), ChooseClass(8),
        SeatNews(SeatState.kept, 17), TakeSeat(17),
        ChooseOption(7, 3, 2), PersonActs(28, 7, 3), MissionBook([BookRow(1, true, 2)]), Marks([MarkRow(7, 0, MarkKind.first)]), UseObject(3, 5), ObjectState(29, [ObjectRow(3, true, false, [1, 2, 3], 4)]),
        DuelFlag(3, FlagState.fallen, DuelEnd.fled, true, [5f, 6f, 0f], 0x4000, [DuelSide("Åsa", 8), DuelSide("Bo", 3)]), DuelBorder(10_000), Forfeit(),
        PlacePieces(1, [aPiece]), ChangePieces(2, [NumberedPiece(7, aPiece)]), RemovePieces(3, [7, 8]), Undo(4, "Åsa"), Redo(5), SetMood(2),
        SetRights(WhoVisits.named, true, [NamedRight("Åsa", WorldRight.build)]), SaveBlueprint(1, "Bro", [7, 8]), VisitWorld("Åsa"),
        WorldBegins(28, "Åsa", WorldRight.build, 2, 300, 1000), WorldPieces(true, [NumberedPiece(7, aPiece)]), PiecesChanged(29, 1, 3, [NumberedPiece(7, aPiece)], [8]),
        WorldRights(WorldRight.own, WhoVisits.friends, [NamedRight("Åsa", WorldRight.visit)]), BuildRefused(3, BuildRefusal.changedSince), Blueprints(1, "Bro", [aPiece]), Renamed(9, 3, "Åsa"),
        Belongings([ItemRow(9_000_000_000, 5, 20, Spot(Box.backpack, 15), 7, 3, [1, 2, 9]), ItemRow(2, 6, 1, Spot(Box.worn, 0))], 3), KnownLooks([1, 7]),
        EquipmentSets([SetRow(1, "Åsa", 5, [SetPiece(0, 2, 7)], 14, [77, 0, 78], [1])]), MoveItem(1, 2, Spot(Box.bag4, 35), 5), UseItem(1, 2), SortBags(1),
        ShowLook(1, 2, 7), SaveSet(1, 10, "Åsa", 5, [77], [0, 1]), WearSet(1, 10), ItemAnswer(1, ItemResult.noRoom),
        deedSamples.expand,
        ChooseWhole(1, [14, 121]), WholeKept(8, [14, 121], [13]), LuckCount(30, [Counted(375, 6, 7)]), levelSamples.expand, forgeSamples.expand
    );
    static assert(samples.length == Messages.length);
    static foreach (i, T; Messages)
    {
        static assert(is(typeof(samples[i]) == T), T.stringof);
        verify(samples[i]);
    }
}

private ubyte[] bytes(const int[] values...) pure @safe
{
    ubyte[] all;
    foreach (v; values)
        all ~= cast(ubyte) v;
    return all;
}

package void golden(T)(T message, const(ubyte)[] expected) pure @safe
{
    ByteWriter writer;
    encode(writer, message);
    assert(writer.bytes == expected, T.stringof);
    assert(decode!T(expected) == message, T.stringof);
}

@safe pure unittest // Frozen opcodes and bytes. A newer refusal reason still decodes.
{
    static assert(Opcode.hello == 1 && Opcode.refused == 2);
    golden(Hello(0x0102_0304_0506_0708UL, 0x1122_3344, [ubyte(0x99), 0x88]), [
        0x08, 0x07, 0x06, 0x05, 0x04, 0x03, 0x02, 0x01,
        0x44, 0x33, 0x22, 0x11, 0x02, 0x00, 0x99, 0x88
    ]);
    golden(Refused(cast(ubyte) RefusedReason.wrongProtocol, 0x1234), [0x01, 0x34, 0x12]);
    assert(decode!Refused([0xFE, 0, 0]).reason == 0xFE);
    const ubyte[] foreign = [8, 7, 6, 5, 4, 3, 2, 1, 0xFE];
    assert(helloProtocol(foreign) == 0x0102_0304_0506_0708UL);
    assertThrown!WireException(decode!Hello(foreign));
    foreach (length; 0 .. 8)
        assertThrown!WireException(helloProtocol(foreign[0 .. length]));
}

@safe pure unittest // Fixed-width fields with no padding, and a one-byte count for nested inputs.
{
    golden(Cooldowns(3, [], 1216), [3, 0, 0, 0, 0, 0xC0, 0x04]);
    golden(Characters([CharacterRow("Bo", 8, 12)]), [1, 2, 'B', 'o', 8, 0, 0, 0, 12, 0, 0, 0]);
    golden(CreateCharacter(3, "Bo", 8), [3, 0, 0, 0, 2, 'B', 'o', 8, 0, 0, 0]);
    golden(CharacterAnswer(3, CharacterResult.nameTaken), [3, 0, 0, 0, 4]);
    golden(Speak(SpeakKind.whisper, "Bo", "hej"), [3, 2, 'B', 'o', 3, 'h', 'e', 'j']);
    golden(Spoken(SpokenKind.yell, 0x1234, "Bo", "hej"), [2, 0x34, 0x12, 2, 'B', 'o', 3, 'h', 'e', 'j']);
    golden(Relate(Wish.ignore, "Bo"), [3, 2, 'B', 'o']);
    golden(Relations([Relation("Bo", RelationKind.friend, true, 8, 2)]), [1, 2, 'B', 'o', 1, 1, 8, 0, 0, 0, 2, 0, 0, 0]);
    golden(SocialNotice(SocialResult.silenced), [22, 0]);
    golden(PartyState(1, 0, [PartyMember("Bo", 8, true)]), [1, 0, 1, 2, 'B', 'o', 8, 0, 0, 0, 1]);
    golden(PartyNews([MemberNews(1, 2, 0x1234, 128, true)]), [1, 1, 2, 0, 0, 0, 0x34, 0x12, 128, 1]);
    golden(Question(7, QuestionKind.journey, "Bo", 20, 1), [7, 0, 0, 0, 2, 2, 'B', 'o', 20, 1, 0, 0, 0, 0]);
    golden(MissionState(3, 1, 4, MissionOutcome.lost, MissionLoss.goal, 7, [GoalNews(2, 1, 3)]), [3, 0, 0, 0, 1, 0, 0, 0, 4, 0, 0, 0, 3, 1, 7, 0, 0, 0, 1, 2, 0, 0, 0, 1, 3, 0]);
    golden(UnitLooks(3, 0x1234, [2], [0x0301_0604], 3), [3, 0, 0, 0, 0x34, 0x12, 1, 2, 0, 0, 0, 1, 4, 6, 1, 3, 3]);
    golden(Attention(3, 0x1234, 2), [3, 0, 0, 0, 0x34, 0x12, 2, 0]);
    golden(PointState(3, [1f, -2f, 0f], 1, 255, 128, [ubyte(40), 99]), [3, 0, 0, 0, 0, 0, 0x80, 0x3F, 0, 0, 0, 0xC0, 0, 0, 0, 0, 1, 255, 128, 2, 40, 99]);
    golden(Returning(3, 9_500, 8, true), [3, 0, 0, 0, 0x1C, 0x25, 8, 0, 0, 0, 1]);
    golden(SeekMatch(true, 4, 6, false), [1, 4, 0, 0, 0, 6, 0]);
    golden(SeatNews(SeatState.kept, 0x1234), [2, 0x34, 0x12, 0, 0]);
    golden(TalkPage(3, 0x1234, 0, 5, [6]), [3, 0, 0, 0, 0x34, 0x12, 0, 0, 0, 0, 5, 0, 0, 0, 1, 6, 0, 0, 0]);
    golden(ChooseOption(0x1234, 5, 6), [0x34, 0x12, 5, 0, 0, 0, 6, 0, 0, 0]);
    golden(MissionBook([BookRow(1, true, 2)]), [1, 1, 0, 0, 0, 1, 2, 0, 0, 0]);
    golden(Marks([MarkRow(0x1234, 0, MarkKind.again)]), [1, 0x34, 0x12, 0, 0, 0, 0, 1]);
    golden(DuelFlag(3, FlagState.fallen, DuelEnd.defeated, true, [1f, 0f, 0f], 0x4000, [DuelSide("Bo", 8)]), [
        3, 0, 0, 0, 2, 1, 1, 0, 0, 0x80, 0x3F, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0x40, 1, 2, 'B', 'o', 8, 0, 0, 0]);
    golden(DuelBorder(10_000), [0x10, 0x27]);
    golden(Forfeit(), []);
    golden(WatchedMoves(27, [Mover(1001, [0, 0, 0], 0, Flags!MoverFlag(MoverFlag.yielded, MoverFlag.inCombat))]), [27, 0, 0, 0, 1, 0xE9, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0x18]);
    golden(Belongings([ItemRow(0x0102_0304_0506_0708UL, 5, 20, Spot(Box.backpack, 15), 7, 2, [1, 0, 0])], 3),
        [1, 8, 7, 6, 5, 4, 3, 2, 1, 5, 0, 0, 0, 20, 0, 3, 15, 7, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0]);
    golden(MoveItem(1, 2, Spot(Box.bag4, 35), 5), [1, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 7, 35, 5, 0]);
    golden(AreaReady(0x1234_5678), [0x78, 0x56, 0x34, 0x12]);
    golden(CastSpell(0x1122_3344, 116, 0x1234, 0x5566_7788, 0x0102_0304), [
        0x44, 0x33, 0x22, 0x11, 0x74, 0x00, 0x00, 0x00,
        0x34, 0x12, 0x88, 0x77, 0x66, 0x55, 4, 3, 2, 1, 0, 0
    ]);
    golden(CastSpell(1, 70, 0, 7, 0, [Input(Flags!MoveButton(MoveButton.forward, MoveButton.right), 0x4000)]), [
        1, 0, 0, 0, 70, 0, 0, 0, 0, 0, 7, 0, 0, 0, 0, 0, 0, 0, 1, 9, 0, 0x40, 0, 0
    ]);
    golden(MoveInput(2, 1, [Input(Flags!MoveButton(MoveButton.forward, MoveButton.jump), 0x1234, -2)]), [
        0x02, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00,
        0x01, 0x41, 0x34, 0x12, 0xFE
    ]);
}

@safe pure unittest // A piece takes 30 bytes with its number: 4 for that, 4 for the thing, 12 for the place, 6 for the turning, 2 for the size, colour and solid.
{
    enum ubyte[] piece = [5, 0, 0, 0, 0xFA, 0, 0, 0, 0x9C, 0xFF, 0xFF, 0xFF, 0x4B, 0, 0, 0, 0, 0, 0, 0, 0x04, 0x35, 0x96, 0, 11, 1];
    golden(PlacePieces(0x1234, [aPiece]), bytes(0x34, 0x12, 0, 0, 1) ~ piece);
    golden(ChangePieces(1, [NumberedPiece(7, aPiece)]), bytes(1, 0, 0, 0, 1, 7, 0, 0, 0) ~ piece);
    golden(RemovePieces(1, [7]), [1, 0, 0, 0, 1, 7, 0, 0, 0]);
    golden(Undo(1, "Bo"), [1, 0, 0, 0, 2, 'B', 'o']);
    golden(Redo(1), [1, 0, 0, 0]);
    golden(SetMood(2), [2, 0, 0, 0]);
    golden(SetRights(WhoVisits.named, true, [NamedRight("Bo", WorldRight.build)]), [2, 1, 1, 2, 'B', 'o', 2]);
    golden(SaveBlueprint(3, "Bro", [7]), [3, 3, 'B', 'r', 'o', 1, 7, 0, 0, 0]);
    golden(VisitWorld("Bo"), [2, 'B', 'o']);
    golden(WorldBegins(3, "Bo", WorldRight.visit, 2, 0x0102, 1000), [3, 0, 0, 0, 2, 'B', 'o', 1, 2, 0, 0, 0, 2, 1, 0xE8, 3]);
    golden(WorldPieces(true, [NumberedPiece(7, aPiece)]), bytes(1, 1, 7, 0, 0, 0) ~ piece);
    golden(PiecesChanged(3, 0x1234, 9, [NumberedPiece(7, aPiece)], [8]), bytes(3, 0, 0, 0, 0x34, 0x12, 9, 0, 0, 0, 1, 7, 0, 0, 0) ~ piece ~ bytes(1, 8, 0, 0, 0));
    golden(WorldRights(WorldRight.own, WhoVisits.friends, null, [GuestName("Bo")]), [3, 1, 0, 1, 2, 'B', 'o']);
    golden(BuildRefused(9, BuildRefusal.changedSince), [9, 0, 0, 0, 8]);
    golden(Blueprints(3, "Bro", [aPiece]), bytes(3, 3, 'B', 'r', 'o', 1) ~ piece);
    static assert(messageInfoFor!ChangePieces.maxBodyBytes == 6_005);       // 4 + 1 + 200 * 30
    static assert(messageInfoFor!PiecesChanged.maxBodyBytes == 6_812);      // 10 + 1 + 6000 + 1 + 800
    static assert(messageInfoFor!WorldPieces.maxBodyBytes == 3_002);
    assertThrown!WireException(decode!RemovePieces([1, 0, 0, 0, 201]));
    assertThrown!WireException(decode!PlacePieces(bytes(1, 0, 0, 0, 1) ~ piece[0 .. 25] ~ ubyte(2)));     // neither solid nor not
}

@safe pure unittest // IEEE floats, two-byte flags and a nested mover.
{
    golden(Snapshot(2, 1, Self([1.0f, -2.0f, 0.0f], [0.0f, 0.0f, 0.0f], 1.0f, 0.5f,
        Flags!MoverFlag(MoverFlag.alive, MoverFlag.mayTurn), 0x4321),
        [Mover(0x1234, [0x0102, 0x0304, 0x0506], 0x0708, Flags!MoverFlag(MoverFlag.inAir))], 3, 1), [
        2, 0, 0, 0, 1, 0, 0, 0,
        0, 0, 0x80, 0x3F, 0, 0, 0, 0xC0, 0, 0, 0, 0,  // position
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,             // velocity
        0, 0, 0x80, 0x3F, 0, 0, 0, 0x3F, 0x0C, 0,      // speeds and flags
        0x21, 0x43, 0, 0, 0, 0, 0,                    // facing, handled request, no travel
        0, 0,                                         // no jump remembered, off no ledge
        1, 0x34, 0x12, 2, 1, 4, 3, 6, 5, 8, 7, 1, 0,    // count and mover
        3, 0, 0, 0, 1, 0                              // three answers, and the last input may still get one
    ]);
    // Alive in the air after a second jump: bits 0, 2 and 7. Another in the air after one: bits 0 and 7.
    ByteWriter twice;
    const second = Snapshot(2, 1, Self([0f, 0f, 0f], [0f, 0f, 0f], 1f, 1f,
        Flags!MoverFlag(MoverFlag.alive, MoverFlag.inAir, MoverFlag.airJumped)),
        [Mover(1, [0, 0, 0], 0, Flags!MoverFlag(MoverFlag.inAir, MoverFlag.airJumped))]);
    encode(twice, second);
    assert(twice.bytes[40 .. 42] == [0x85, 0] && twice.bytes[62 .. 64] == [0x81, 0]);
    golden(JumpResult(331, 1, 235, 239, JumpResultKind.started), [
        75, 1, 0, 0, 1, 0, 0, 0, 235, 0, 0, 0, 239, 0, 0, 0, 1
    ]);
}

@safe pure unittest // Limits count bytes, and exact maxima are derived from the layout.
{
    static assert(messageInfoFor!Hello.maxBodyBytes == 270);
    static assert(messageInfoFor!MoveInput.maxBodyBytes == 57);
    static assert(messageInfoFor!SpawnUnit.maxBodyBytes == 1_513);
    static assert(messageInfoFor!Vitals.maxBodyBytes == 16);
    static assert(messageInfoFor!Snapshot.maxBodyBytes == 1_144);   // 51 + 37 + 88 * 12
    static assert(messageInfoFor!ForcedOwner.maxBodyBytes == 91);
    static assert(messageInfoFor!TravelPoint.maxBodyBytes == 29);
    static assert(messageInfoFor!JumpResult.maxBodyBytes == 17);
    static assert(messageInfoFor!MatchState.maxBodyBytes == 47);
    static assert(messageInfoFor!Speak.maxBodyBytes == 306);       // 1 + 49 + 256
    static assert(messageInfoFor!Relations.maxBodyBytes == 8_926);  // 1 + 255 * (25 + 1 + 1 + 4 + 4)

    verify(Hello(protocolHash, 1, new ubyte[256]));
    verify(MoveInput(1, 0, new Input[12]));
    verify(SpawnUnit(1, 2, UnitKind.player, 3, 0, 0, 80, "åååååååååååå", [0.0f, 0.0f, 0.0f],
        0, 100, 100, PowerKind.mana, 100, 100, Flags!MoverFlag.init, new AuraState[64]));
    verify(Snapshot(1, 0, Self([0.0f, 0.0f, 0.0f], [0.0f, 0.0f, 0.0f], 1.0f, 1.0f, Flags!MoverFlag.init, 0, 1, [TravelState(4, 1, [42f, 0f], 7f, 0, 7f, 1f)]), new Mover[88]));
    verify(MatchState(1, MatchPhase.running, 10, 255, new ushort[10]));
}

@safe pure unittest // Malformed counts, UTF-8, enum values and flag bits.
{
    auto hello = new ubyte[14];
    hello[12 .. 14] = [1, 1];  // 257
    assertThrown!WireException(decode!Hello(hello));
    hello[13] = 0;            // 1, with no ticket bytes following
    assertThrown!WireException(decode!Hello(hello));

    auto input = new ubyte[13];
    input[8] = 13;
    assertThrown!WireException(decode!MoveInput(input));
    input[8 .. 10] = [1, 0x80];
    assertThrown!WireException(decode!MoveInput(input));

    auto spawn = new ubyte[50];
    spawn[6] = 1;      // UnitKind.player
    spawn[38] = 1;     // PowerKind.mana when the name is empty
    spawn[45] = 65;    // aura count
    assertThrown!WireException(decode!SpawnUnit(spawn[0 .. 48]));
    spawn[45] = 0;
    spawn[44] = 32;     // high byte of flags, bit 13, the first that is none
    assertThrown!WireException(decode!SpawnUnit(spawn[0 .. 48]));
    spawn[44] = 0;
    spawn[15] = 25;    // UTF-8 byte count
    assertThrown!WireException(decode!SpawnUnit(spawn));
    spawn[15 .. 17] = [1, 0xFF];
    assertThrown!WireException(decode!SpawnUnit(spawn));
    spawn[16] = 'a';
    spawn[39] = 1;     // PowerKind.mana after a one-byte name
    assertThrown!WireException(decode!SpawnUnit(spawn[0 .. 48]));
    spawn[47] = 100;
    assert(decode!SpawnUnit(spawn).secondary == 100);
    assert(decode!SpawnUnit(spawn).name == "a" && !decode!SpawnUnit(spawn).looks.length);
    assert(decode!SpawnUnit(spawn[0 .. 48] ~ cast(ubyte[]) [1, 7, 0, 0, 0, 1, 9, 0, 0, 0]).looks == [7]);
    assert(decode!SpawnUnit(spawn[0 .. 48] ~ cast(ubyte[]) [1, 7, 0, 0, 0, 1, 9, 0, 0, 0]).colours == [9]);
    spawn[48] = 0;
    spawn[49] = 9;     // colours
    assertThrown!WireException(decode!SpawnUnit(spawn ~ new ubyte[36]));
    spawn[48] = 17;    // looks
    assertThrown!WireException(decode!SpawnUnit(spawn ~ new ubyte[68]));

    auto snapshot = new ubyte[58];
    snapshot[41] = 32;  // High byte of self.flags
    assertThrown!WireException(decode!Snapshot(snapshot));
    snapshot[41] = 0;
    snapshot[48] = 2;
    assertThrown!WireException(decode!Snapshot(snapshot));
    snapshot[48] = 0;
    assert(!decode!Snapshot(snapshot).movers.length);
    snapshot[51] = 89; // mover count
    assertThrown!WireException(decode!Snapshot(snapshot));

    auto match = new ubyte[9];
    match[4] = 2;      // MatchPhase.running
    match[8] = 11;
    assertThrown!WireException(decode!MatchState(match));
    assertThrown!WireException(decode!Goodbye([0]));
    assert(decode!Goodbye([7]).reason == GoodbyeReason.noStorage);
    assertThrown!WireException(decode!Goodbye([8]));

    ByteWriter writer;
    const overlong = Hello(0, 0, new ubyte[257]);
    assertThrown!WireException(encode(writer, overlong));
}

@safe pure unittest // A bounded decoder may accept valid random bodies. Errors are WireException.
{
    auto random = Random(8);
    static foreach (T; Messages)
    {{
        size_t refused;
        ubyte[messageInfoFor!T.maxBodyBytes + 8] noise;
        foreach (attempt; 0 .. 2_000)
        {
            const length = random.below(messageInfoFor!T.maxBodyBytes + 8);
            foreach (ref b; noise[0 .. length])
                b = cast(ubyte) random.next;
            try
                decode!T(noise[0 .. length]);
            catch (WireException)
                ++refused;
        }
        assert(refused != 0, T.stringof);
    }}
}

@safe pure unittest // The generator rejects unbounded fields and unsupported types.
{
    static struct Unbounded { string name; }
    static struct UnboundedNested { @MaxLength(1) Unbounded[] inner; }
    static struct UnboundedElement { @MaxLength(1) string[] values; }
    static struct OverCount { @MaxLength(65_536) ubyte[] values; }
    static union Choice { int i; float f; }
    static struct WithUnion { Choice choice; }
    @ToClient(Opcode.snapshot) @OnChannel(Channel.unreliable) @AllowedIn(State.inArea)
    static struct TooBig { @MaxLength(1_147) ubyte[] values; }
    @ToServer(Opcode.hello) @OnChannel(Channel.reliable) @AllowedIn(State.newConnection) @Rate(1)
    static struct BigHello { @MaxLength(509) ubyte[] ticket; }

    static assert(!__traits(compiles, decode!Unbounded([])));
    static assert(!__traits(compiles, decode!UnboundedNested([])));
    static assert(!__traits(compiles, decode!UnboundedElement([])));
    static assert(!__traits(compiles, decode!OverCount([])));
    static assert(!__traits(compiles, decode!WithUnion([])));
    static assert(!__traits(compiles, messageInfoFor!TooBig.maxBodyBytes));
    static assert(!__traits(compiles, messageInfoFor!BigHello.maxBodyBytes));
    static assert(protocolHash != 0);

    static struct Toggle { bool value; }
    golden(Toggle(true), [1]);
    assertThrown!WireException(decode!Toggle([2]));
}
