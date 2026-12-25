/// What the windows say of things: titles, qualities and the light on a line of its own. Rows; all ours.
module engine.client.goods.rows;

import engine.client.view.clothing : Garment;
import engine.core.ids : Id;
import engine.core.table : Key, MaxLength, Numbered, Optional, Ref, Table;
import engine.game.colouring : Colouring;
import engine.game.forging : ForgeTables;
import engine.game.itemdefs : ItemDef, ItemId, QualityDef, QualityId;
import engine.protocol.forge : DesignRow;
import engine.protocol.items : ItemResult;
import engine.ui.defs : ColourDef, ColourId;
import std.conv : text;

alias ShimmerId = Id!"shimmer";

@Table("item_looks") struct ItemLookDef
{
    @Key @Numbered uint id;
    @Ref!ItemDef ItemId item;
    @MaxLength(40) string title;
    @MaxLength(160) string text;
    @MaxLength(80) string source;               /// where it came from
    @MaxLength(64) string picture;
}

/// A line of its own. Of several one is shown at a time, in the order of the rows.
@Table("item_thoughts") struct ItemThoughtDef
{
    @Key @Numbered uint id;
    @Ref!ItemDef ItemId item;
    @MaxLength(60) string text;
}

@Table("quality_looks") struct QualityLookDef
{
    @Key @Numbered uint id;
    @Ref!QualityDef QualityId quality;
    @MaxLength(20) string word;
    @Ref!ColourDef ColourId colour;
    bool own;                                   /// the colour of whoever wears it instead
    @MaxLength(64) string seal, frame;          /// pictures. Both are white and take the colour
    @Optional @Ref!ShimmerDef ShimmerId shimmer;
}

/// How such a line shines.
@Table("shimmers") struct ShimmerDef
{
    @Key @Numbered ShimmerId id;
    @Ref!ColourDef ColourId colour, light;
    bool own;                                   /// the line has the colour of whoever wears it
    ushort passMs, restMs;                      /// of the light over the line, or of one swell, and until the next
    float width = 6;                            /// of the light, in heights of the line
    bool pulse;                                 /// the whole line swells and no light passes
    bool once;
    ushort turnMs;                              /// until the next line
}

@Table("item_answer_texts") struct ItemAnswerTextDef
{
    @Key @Numbered uint id;
    ItemResult result;
    @MaxLength(60) string text;
}

struct GoodsRows
{
    const(ItemDef)[] items;
    const(ItemLookDef)[] looks;
    const(ItemThoughtDef)[] thoughts;
    const(QualityLookDef)[] qualities;
    const(ShimmerDef)[] shimmers;
    const(ItemAnswerTextDef)[] answers;
    const(Garment)[] garments;
    const ForgeTables forge;

@safe:

    /// Null for one that this client does not know.
    const(ItemDef)* item(uint id) const return
    {
        foreach (i, ref row; items)
            if (row.id.value == id)
                return &items[i];
        return null;
    }

    const(ItemLookDef)* look(uint id) const return
    {
        foreach (i, ref row; looks)
            if (row.item.value == id)
                return &looks[i];
        return null;
    }

    ref const(QualityLookDef) quality(QualityId id) const return
    {
        foreach (i, ref row; qualities)
            if (row.quality == id)
                return qualities[i];
        throw new Exception(text("there is no look for the quality ", id.value));
    }

    /// What a forged piece is called: by whoever designed it, or after its shape.
    string titleIn(const DesignRow design) const
    {
        foreach (ref row; forge.shapes)
            if (!design.name.length && row.id.value == design.shape)
                return row.title;
        return design.name;
    }

    /// The name, the shape and the material of a design.
    string pieceIn(const DesignRow design) const
    {
        string title;
        foreach (ref row; forge.shapes)
            if (row.id.value == design.shape)
                title = row.title;
        return text(design.name.length ? design.name ~ ", " : "", title, ", ", materialIn(design));
    }

    /// How it looks when it is worn, or 0.
    uint lookOf(const DesignRow design) const
    {
        foreach (ref row; forge.looks)
            if (row.shape.value == design.shape && row.material.value == design.material)
                return row.look.value;
        return 0;
    }

    /// Its colours and its sign at the place where it is worn: engine.game.colouring.
    uint colouringOf(const DesignRow design) const
    {
        foreach (ref row; forge.shapes)
            if (row.id.value == design.shape)
                if (const thing = item(row.item.value))
                    return Colouring(cast(ubyte) design.cloth, cast(ubyte) design.edge, cast(ubyte) design.sign, thing.place).number;
        return 0;
    }

    string materialIn(const DesignRow design) const
    {
        foreach (ref row; forge.materials)
            if (row.id.value == design.material)
                return row.title;
        return null;
    }

    const(ShimmerDef)* shimmer(ShimmerId id) const return
    {
        return id ? &shimmers[id.value - 1] : null;
    }

    const(string)[] thoughtsOf(uint id) const
    {
        string[] all;
        foreach (ref row; thoughts)
            if (row.item.value == id)
                all ~= row.text;
        return all;
    }

    string answer(ItemResult result) const
    {
        foreach (ref row; answers)
            if (row.result == result)
                return row.text;
        throw new Exception(text("there is no text for the answer ", result));
    }
}
