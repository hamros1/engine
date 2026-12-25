/// How a screen is described: rows of widgets, after WoW's model.
module engine.ui.defs;

import engine.core.ids : Id;
import engine.core.math : Vec2, Vec4;
import engine.core.table : Key, MaxLength, Numbered, Optional, Ref, Table;

/// From back to front.
enum Strata : ubyte { world, background, low, medium, high, dialog, fullscreen, fullscreenDialog, tooltip }

/// Inside one level of a strata, from back to front.
enum Layer : ubyte { background, border, artwork, overlay, highlight }

enum Point : ubyte { same, topLeft, top, topRight, left, center, right, bottomLeft, bottom, bottomRight }

enum Kind : ubyte
{
    frame,      /// holds others and draws nothing
    picture,    /// or a plain colour when it names no picture
    text,
    bar,        /// a picture of which a share shows, from the left
    sweep,      /// darkens the share of a clock's round that is still ahead, or with back, what is already gone
}

enum Side : ubyte { center, left, right }
enum Outline : ubyte { none, normal, thick }

alias ColourId = Id!"colour";
alias TextStyleId = Id!"text style";

/// Colours have names for what they mean, so that a player can change them.
@Table("colours") struct ColourDef
{
    @Key @Numbered ColourId id;
    Vec4 value = Vec4(1, 1, 1, 1);
}

@Table("text_styles") struct TextStyleDef
{
    @Key @Numbered TextStyleId id;
    @MaxLength(64) string font;         /// the file
    float height = 0;                   /// in units of the screen, as everything here
    Outline outline;
    Vec2 shadow;                        /// right and up
    bool inWorld;                       /// the window's diagonal has 1280 of its units, as WoW counts what hangs over units in the world
    @Ref!ColourDef ColourId colour;
    ubyte leastPixels;                  /// so high at least, however small the window is
}

/// One part of a screen. The first row of a screen is its root, and others may name any row of the same screen, or nothing for the root.
/// Lengths are in units of which the screen is 768 high; y grows upwards, as in WoW.
@Table("widgets") struct WidgetDef
{
    @Key @Numbered uint id;
    @MaxLength(24) string screen;
    @MaxLength(24) string name;
    @MaxLength(24) string parent;
    Kind kind;
    Strata strata;                      /// of the root; its parts share it, and so does a screen that is made inside it
    ubyte raise;                        /// levels above its parent, beside the one that a frame always has
    Layer layer;
    bool hidden;
    bool clickable;                     /// takes a click for its screen

    Vec2 size;
    bool fill;                          /// covers its parent. Otherwise it needs at least one anchor
    Point point;                        /// this point of it
    @MaxLength(24) string to;           /// lies at this widget
    Point at;                           /// at this point; the same one unless it says otherwise
    Vec2 offset;
    Point point2;
    @MaxLength(24) string to2;
    Point at2;
    Vec2 offset2;

    @MaxLength(80) string picture;
    Vec4 part = Vec4(0, 0, 1, 1);       /// left, top, right and bottom of the piece; left and right may be swapped
    @Optional @Ref!ColourDef ColourId colour;
    float alpha = 1;
    bool adds;                          /// light instead of paint
    bool back;                          /// of a sweep

    @Optional @Ref!TextStyleDef TextStyleId style;
    Side side;
    bool wraps;
    @MaxLength(64) string text;
}
