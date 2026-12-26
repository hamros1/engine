/// What one takes home from a mission that has several forms: which of them are open, what was won, what one shows of it, and what others nearby see.
/// A form is its number within its mission, from 1. Everything that a client sends here is a wish. PLANS.md, section 57.
module engine.protocol.deeds;

import engine.core.table : MaxLength;
import engine.protocol.party : largestParty;
import engine.protocol.schema : AllowedIn, Channel, OnChannel, Opcode, Rate, State, ToClient, ToServer;
import std.meta : AliasSeq;

/// To the place of this mission, in this form, with everybody in the party who wants to come. ChoosePlace is the same with the first form.
@ToServer(Opcode.chooseForm) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(2)
struct ChooseForm
{
    uint mission;
    ubyte form;
}

/// What a deed can give. Golden: the title of that number, in gold. Sign: what one shows at the start of a round. What is the number of a row.
enum DeedKind : ubyte { title = 1, golden = 2, shadow = 3, sign = 4, item = 5, spirit = 6, material = 7 }

struct Deed
{
    DeedKind kind;
    uint what;
}

struct FormRow
{
    uint mission;
    ubyte form;
    bool isOpen;                        /// they may choose it, with the party that they have now
    bool isWon;                         /// they themselves
    bool withVow;                       /// won with a vow
    ushort marks;                       /// that they have of it
    uint bestMs;                        /// their best time alone, or 0
    ubyte friends;                      /// how many were with them when they won it for the first time
}

/// A vow that limits whoever swears it, with which they have won a title. That makes it golden.
struct VowRow
{
    uint vow;                           /// a talent
    ubyte friends;                      /// how many were with them the first time
}

struct TitleRow
{
    uint title;
    uint mission;                       /// for this form of it
    ubyte form;
    ubyte friends;                      /// likewise, whatever they had sworn
    @MaxLength(8) VowRow[] vows;
}

/// The player's own, all of it: when they come into the world, whenever it changes, and after every BuyWithMarks.
@ToClient(Opcode.formsKnown) @OnChannel(Channel.reliable) @AllowedIn(State.afterLogin)
struct FormsKnown
{
    @MaxLength(48) FormRow[] all;
    @MaxLength(48) TitleRow[] titles;
    @MaxLength(96) Deed[] owned;        /// shadows, signs and spirits. Items are told of as items
}

/// A fight in a form is over for this player, and it is saved. Also of one that was lost, if it gave marks.
@ToClient(Opcode.formWon) @OnChannel(Channel.reliable) @AllowedIn(State.afterLogin)
struct FormWon
{
    uint mission;
    ubyte form;
    bool isWon;
    uint tookMs;                        /// from when the fight began. 0 if it was lost
    ushort marks, forHelping;           /// new ones, and how many of them for whoever won it for the first time
    bool isBest;                        /// nobody has been faster alone
    bool isFirst;                       /// nobody had won it before this group
    @MaxLength(8) uint[] vows;          /// kept from the first step to the last, and new for this form
    @MaxLength(16) Deed[] gained;       /// what is new
}

/// What this unit shows of what its player has done, each a row or 0. Of everybody who shows something, when they appear, which in a match is
/// before the first round, and whenever it changes.
@ToClient(Opcode.deeds) @OnChannel(Channel.reliable) @AllowedIn(State.inArea)
struct Deeds
{
    uint tick;
    ushort unit;
    uint title;
    uint vow;                           /// the title is golden, and this is the sign beside it. 0: it is plain
    uint mission;                       /// the title was won for this form of it
    ubyte form;
    ubyte friends;                      /// with so many, and with the vow if there is one
    uint shadow, sign;
}

/// From now on they show this, and nothing where there is a 0. Vow: which one stands beside a golden title. 0 is the first they won it with.
@ToServer(Opcode.chooseDeeds) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(4)
struct ChooseDeeds
{
    uint title, vow, shadow, sign;
}

/// From somebody who stands near and has it.
@ToServer(Opcode.buyWithMarks) @OnChannel(Channel.reliable) @AllowedIn(State.inArea) @Rate(2)
struct BuyWithMarks
{
    ushort unit;
    uint ware;
}

struct FirstName
{
    @MaxLength(24) string name;
}

struct FirstRow
{
    uint mission;
    ubyte form;
    @MaxLength(largestParty) FirstName[] names;     /// who won it before anybody else, or nobody yet
    @MaxLength(24) string fastest;                  /// who was the fastest alone, or nobody
    uint fastestMs;
}

/// How many people of a thousand have it.
struct DeedShare
{
    Deed deed;
    ushort ofThousand;
}

/// What everybody may know, the same for all: when one comes into the world and whenever it changes. The shares are counted once an hour at most.
@ToClient(Opcode.firstWins) @OnChannel(Channel.reliable) @AllowedIn(State.afterLogin)
struct FirstWins
{
    @MaxLength(48) FirstRow[] all;
    @MaxLength(96) DeedShare[] shares;
}

alias DeedMessages = AliasSeq!(ChooseForm, FormsKnown, FormWon, Deeds, ChooseDeeds, BuyWithMarks, FirstWins);
