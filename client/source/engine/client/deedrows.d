/// The rows that name what one can earn in the forms of a mission, and the walls that remember it. All ours.
module engine.client.deedrows;

import engine.core.math : Vec3;
import engine.core.table : Key, MaxLength, Numbered, Optional, Ref, Table;
import engine.game.defs : MapId, TalentId;
import engine.game.mapdata : MapDef;
import engine.game.talentdefs : TalentDef;
import engine.protocol.deeds : Deed, DeedKind;
import engine.uimodel.views : TooltipView;
import std.array : replace;
import std.conv : to;

/// Its number is what the server says of whoever shows it.
@Table("titles") struct TitleDef
{
    @Key uint id;
    @MaxLength(40) string name;
    @MaxLength(60) string deed;     /// what one did for it
}

/// What a title in gold shows beside it.
@Table("vow_signs") struct VowSignDef
{
    @Key @Numbered uint id;
    @Optional @Ref!TalentDef TalentId talent;       /// the vow. What the server says of whoever shows it
    @MaxLength(24) string name;
    @MaxLength(40) string picture;
    @MaxLength(60) string limit;    /// what the vow forbade, as the end of a sentence
}

/// Where the names of the first winners hang.
@Table("winner_walls") struct WinnerWallDef
{
    @Key @Numbered uint id;
    @Ref!MapDef MapId map;
    Vec3 position;                  /// of the middle of the board
    float facing = 0;               /// degrees: where its front looks
    float reach = 0;                /// yards: one reads it from no farther away
    @MaxLength(40) string title;
}

/// What the interface says of a deed. {form}, {before}, {time}, {count}, {what} and {who} are filled in.
enum DeedLine : ubyte { won, lost, took, marks, mark, helping, helpingOne, title, golden, shadow, sign, item, spirit, material, first, fastest, sealOpen, sealWon, sealShut, nobody, alone, withOne, withTwo, howMany, fewer, showShadow, showSign }

@Table("deed_texts") struct DeedTextDef
{
    @Key @Numbered uint id;
    DeedLine line;
    @MaxLength(100) string text;
}

/// What a form of a mission is called, and which one opens it, or 0. The app takes it from the rows of the rules.
struct FormWords
{
    uint mission;
    ubyte form;
    string name;
    ubyte opener;
}

/// What something that one can earn is called, if it is no title: a shadow and a ring by whom they come from. The app takes it from the rows that own it.
struct DeedName
{
    DeedKind kind;
    uint what;
    string name;
}

struct DeedRows
{
    const(TitleDef)[] titles;
    const(WinnerWallDef)[] walls;
    const(DeedTextDef)[] texts;
    const(VowSignDef)[] signs;
    const(FormWords)[] forms;
    const(DeedName)[] names;

@safe:

    /// Nothing for 0, or for one that nobody knows here.
    string titleOf(uint id) const
    {
        foreach (ref row; titles)
            if (row.id == id)
                return row.name;
        return null;
    }

    /// Of something without a name the player still hears that it is there.
    string nameOf(Deed one) const
    {
        foreach (ref row; names)
            if (row.kind == one.kind && row.what == one.what)
                return row.name;
        return one.kind.to!string ~ " " ~ one.what.to!string;
    }

    string formOf(uint mission, ubyte form) const
    {
        foreach (ref row; forms)
            if (row.mission == mission && row.form == form)
                return row.name;
        return null;
    }

    ubyte openerOf(uint mission, ubyte form) const
    {
        foreach (ref row; forms)
            if (row.mission == mission && row.form == form)
                return row.opener;
        return 0;
    }

    string vowOf(uint vow) const
    {
        foreach (ref row; signs)
            if (vow && row.talent.value == vow)
                return row.name;
        return null;
    }

    /// The picture beside a title in gold, or none for a vow that has no sign.
    string signOf(uint vow) const
    {
        foreach (ref row; signs)
            if (vow && row.talent.value == vow)
                return row.picture;
        return null;
    }

    /// What one reads when pointing at somebody: the title, how many have it, and the deed with the limit of the vow. Friends is how many went along, and
    /// share how many people of a thousand have it.
    TooltipView told(string person, uint title, uint vow, uint friends, uint share) const
    {
        TooltipView tip = {title: person};
        foreach (ref row; titles)
            if (row.id == title)
            {
                tip.cost = row.name;
                tip.cast_ = share ? text(DeedLine.howMany).replace("{count}", share.to!string) : text(DeedLine.fewer);
                tip.description = row.deed ~ " " ~ text(friends == 0 ? DeedLine.alone : friends == 1 ? DeedLine.withOne : DeedLine.withTwo);
                foreach (ref sign; signs)
                    if (vow && sign.talent.value == vow)
                        tip.description ~= ", " ~ sign.limit;
                tip.description ~= ".";
            }
        return tip;
    }

    string text(DeedLine line) const
    {
        foreach (ref row; texts)
            if (row.line == line)
                return row.text;
        throw new Exception("there is no text for a deed");
    }
}

unittest // the sentence of the approved page
{
    const DeedRows rows = {titles: [TitleDef(1, "Taught by the Sea", "Beat the Sea's Last Form")], signs: [VowSignDef(1, TalentId(9), "Bare Vow", "", "without ever using a defence")],
        texts: [DeedTextDef(1, DeedLine.withTwo, "with two friends"), DeedTextDef(2, DeedLine.howMany, "{count} in 1000 have it"), DeedTextDef(3, DeedLine.alone, "alone")]};
    const gold = rows.told("Mirel", 1, 9, 2, 3), plain = rows.told("Mirel", 1, 0, 0, 3);
    assert(gold.description == "Beat the Sea's Last Form with two friends, without ever using a defence." && gold.cast_ == "3 in 1000 have it");
    assert(plain.description == "Beat the Sea's Last Form alone." && rows.told("Mirel", 0, 0, 0, 0).cost == "");
}
