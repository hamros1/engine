/// The screens over a fight, with fonts and pictures from its file source.
module engine.apps.studio.screen;

import engine.apps.studio.raising : forge;
import engine.apps.studio.shapes : PieceDef;
import engine.apps.studio.tables : goodsOf, LookTables, numbersIn;
import engine.assets.content : Content;
import engine.assets.cooked : readSquare;
import engine.assets.files : FileSource;
import engine.assets.texture : PixelFormat, TextureData;
import engine.client.bars : Bars;
import engine.client.bookrows : BookRows;
import engine.client.chat.rows : ChatRows;
import engine.client.deedrows : DeedName, DeedRows, FormWords;
import engine.client.errandrows : ErrandRows;
import engine.client.hud : Hud;
import engine.client.input.bindings : Bindings;
import engine.client.macros : Macros;
import engine.client.looks : Looks, SpellLooks;
import engine.client.view.bulk : Bulk;
import engine.core.math : Vec4;
import engine.game.defs : ClassId;
import engine.formats.blp : readBlp;
import engine.platform.fonts : drawGlyphs;
import engine.protocol.deeds : DeedKind;
import engine.protocol.social : isPrinted;
import engine.render.renderer : Renderer;
import engine.scene.font : Font, makeFont, Sheet;
import engine.scene.frame : AssetId;
import engine.ui.defs : ColourId, TextStyleDef, TextStyleId;
import engine.ui.ui : Ui;
import std.conv : text;

Looks looksOf(const LookTables tables)
{
    import std.algorithm : map;
    import std.array : array;

    return Looks(SpellLooks(tables.spellLooks), tables.classLooks, tables.powerLooks, tables.failureTexts, tables.outcomeTexts, tables.colours,
        tables.dispelTypes, tables.spellTexts, tables.tooltipTexts, tables.diminishingLooks, tables.kindLooks, tables.encounterPhases, tables.talkTexts,
        ErrandRows(tables.missionTexts, tables.goalTexts, tables.paperPlaces, tables.lookShapes, tables.missionStages, tables.optionTexts, tables.missionGoals, tables.objects,
            tables.objectPapers, tables.talks, tables.talkOptions, tables.people, tables.wayPoints, tables.lookTrades), tables.practice.map!(row => row.class_).array,
        BookRows(tables.spellCategories, tables.spellCombos, tables.categoryLooks), goodsOf(tables),
        DeedRows(tables.titles, tables.winnerWalls, tables.deedTexts, tables.vowSigns, formsOf(tables), namesOf(tables)), tables.missionForms, tables.levelTexts, tables.builds);
}

/// The messages count forms by their order within the mission, and so does the one that opens another.
private FormWords[] formsOf(const LookTables tables)
{
    FormWords[] all;
    foreach (ref row; tables.missionForms)
    {
        FormWords words = {mission: row.mission.value, form: row.order, name: row.name};
        foreach (ref other; tables.missionForms)
            if (row.opens && other.id == row.opens)
                words.opener = other.order;
        all ~= words;
    }
    return all;
}

/// Spirits have no rows yet.
private DeedName[] namesOf(const LookTables tables)
{
    DeedName[] names;
    foreach (ref row; tables.shadows)
        names ~= DeedName(DeedKind.shadow, row.id, row.whose);
    foreach (ref row; tables.signs)
        names ~= DeedName(DeedKind.sign, row.id, row.whose);
    foreach (ref row; tables.itemLooks)
        names ~= DeedName(DeedKind.item, row.item.value, row.title);
    foreach (ref row; tables.forgeMaterials)
        names ~= DeedName(DeedKind.material, row.id.value, row.title);
    return names;
}

/// The bars that the player changes. They too come from a file of this machine.
Bars barsOf(const LookTables tables, const Content content)
{
    import std.algorithm : map;
    import std.array : array;

    return new Bars(content.namesIn("classes"), content.namesIn("spells"), tables.spells.map!(row => row.id).array);
}

Macros macrosOf(const LookTables tables, const Content content)
{
    import std.algorithm : map;
    import std.array : array;

    return new Macros(content.namesIn("classes"), content.namesIn("spells"), tables.spells.map!(row => row.id).array);
}

/// The keys at the start. The player's own come from a file of this machine.
Bindings bindingsOf(const LookTables tables, const Content content)
{
    return new Bindings(tables.commands, content.namesIn("commands"), tables.bindings);
}

Hud hudOf(const LookTables tables, const Content content)
{
    return new Hud(tables.widgets, tables.textStyles, tables.colours, bindingsOf(tables, content), numbersIn!ColourId(content, "colours"), chatOf(tables));
}

private ChatRows chatOf(const LookTables tables)
{
    string[ClassId] classes;
    foreach (ref row; tables.classLooks)
        classes[row.class_] = row.title;
    auto rows = ChatRows(tables.chatCommands, tables.chatKinds, tables.socialTexts, tables.mapLooks, classes, tables.duelTexts);
    rows.check();
    return rows;
}

/// Gives the renderer every picture that the rows name.
void loadPictures(Renderer renderer, FileSource files, const LookTables tables)
{
    import std.algorithm : endsWith;

    bool[string] done;
    void add(string path)
    {
        if (path == "" || path in done)
            return;
        done[path] = true;
        const picture = path.endsWith(".rgba") ? readSquare(files.read(path)) : readBlp(files.read(path ~ ".blp"));
        renderer.add(AssetId.of(path), picture, false, false);
    }
    foreach (ref row; tables.widgets)
        add(row.picture);
    foreach (ref row; tables.spellLooks)
        add(row.picture);
    foreach (ref row; tables.marks)
        add(row.picture);
    foreach (ref row; tables.categoryLooks)
        add(row.sign);
    foreach (ref row; tables.itemLooks)
        add(row.picture);
    foreach (ref row; tables.qualityLooks)
    {
        add(row.seal);
        add(row.frame);
    }
    foreach (ref row; tables.vowSigns)
        add(row.picture);
    foreach (ref row; tables.forgeMaterials)
        add(row.picture);
    foreach (ref row; tables.forgeSigns)
        add(row.picture);
}

/// Gives the renderer the shape of everything that is used or worn, and of what hangs on it. Where the lamps are on each.
const(Vec4)[][string] forgeThings(Renderer renderer, const PieceDef[] pieces, const LookTables tables)
{
    const(Vec4)[][string] lamps;
    string[] things;
    void add(string thing)
    {
        if (thing.length && thing !in lamps)
        {
            lamps[thing] = null;
            things ~= thing;
        }
    }
    foreach (ref row; tables.lookShapes)
        add(row.thing);
    foreach (ref row; tables.forgeScenes)
    {
        add(row.hammer);
        add(row.tongs);
    }
    foreach (ref row; tables.objects)
    {
        add(row.restThing);
        add(row.usedThing);
    }
    foreach (ref row; tables.objectPapers)
        add(row.thing);
    foreach (thing, const ref one; forge(renderer, pieces, things))
        lamps[thing] = one.lamps;
    return lamps;
}

/// Draws the letters again whenever the window has another height.
struct FontMaker
{
    private Renderer renderer;
    private FileSource files;
    private const(TextStyleDef)[] styles;
    private const(ubyte)[][string] read;
    private uint width, height;
    private float unit = 0;

    this(Renderer renderer, FileSource files, const TextStyleDef[] styles)
    {
        this.renderer = renderer;
        this.files = files;
        this.styles = styles;
    }

    void fit(Hud hud, uint width, uint height, Ui other = null)
    {
        const unit = hud.unitIn(width, height);
        if (width == 0 || height == 0 || width == this.width && height == this.height && unit == this.unit)
            return;
        this.width = width;
        this.height = height;
        this.unit = unit;
        dchar[] letters;
        foreach (dchar letter; 0 .. 0x100)
            if (isPrinted(letter))
                letters ~= letter;
        Font[] fonts;
        foreach (i, ref style; styles)
        {
            if (style.font !in read)
                read[style.font] = files.read(style.font);
            const pixels = Ui.pixelsOf(style, width, height, unit);
            const id = AssetId.of(text("letters ", i));
            Sheet sheet;
            fonts ~= makeFont(drawGlyphs(read[style.font], pixels, letters), pixels, style.outline, id, sheet);
            renderer.add(id, TextureData(PixelFormat.rgba8, sheet.width, sheet.height, [sheet.pixels]), false, false);
        }
        hud.resize(width, height, fonts, unit);
        if (other)
            other.resize(width, height, fonts, unit);
    }
}
