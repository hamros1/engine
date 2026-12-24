/// What the screen says of deeds: titles, shadows and rings of whoever is near, what a fight has given, who won first, and what the player chooses to show.
module engine.client.deedviews;

import engine.client.deedrows;
import engine.client.online : Online;
import engine.client.play : Play;
import engine.game.space : distance;
import engine.game.unit : UnitId;
import engine.protocol.deeds;
import engine.uimodel.views : EntranceView, GainsView, NameView, PaperPlace, ScreenView, SealView, ShowView, TooltipView, WallView;
import std.array : join, replace;
import std.conv : text, to;
import std.format : format;
import std.math : hypot, isNaN;

package final class DeedTeller
{
    private Online online;
    private GainsView last;

    this(Online online) { this.online = online; }

    /// Behind whom something stands, and what the player has clicked in the window.
    void follow(Play play)
    {
        auto shadows = new uint[play.world.units.length], signs = new uint[play.world.units.length];
        foreach (i, ref unit; play.world.units)
        {
            const all = shownBy(unit.id);
            shadows[i] = all.shadow;
            signs[i] = all.sign;
        }
        play.shadows.earned = shadows;
        play.signs.earned = signs;
        auto window = play.presentation.hud.windows.shows;
        if (window.wishes.length)
            online.send(chosen(shownBy(play.own), window.wishes));
        window.wishes = null;
    }

    /// In a fight only the name is seen.
    void tell(ref ScreenView all, Play play)
    {
        const rows = &play.presentation.looks.deeds;
        auto news = &online.client.deeds;
        const own = &play.world.unit(play.own), calm = !online.client.world.hasMatch && !own.inCombat;
        foreach (ref view; all.names)
        {
            const shown = shownBy(UnitId(view.unit));
            if (calm && !view.person && !play.world.unit(UnitId(view.unit)).inCombat)
                titled(view, *rows, shown);
        }
        if (calm)
            all.person = pointedAt(play, *rows);
        if (online.client.world.hasMatch)
        {
            all.startsIn = play.signs.left;
            all.entrances = all.startsIn > 0 ? entrances(play, *rows) : null;
        }
        if (all.boss.there)
            all.boss.form = rows.formOf(online.client.world.mission.mission, online.client.world.mission.form);
        foreach (ref place; all.paper.places)
            place.seals = sealsOf(*rows, news.own.all, place.mission);
        all.shows = showsOf(*rows, news.own, shownBy(play.own));
        all.wall = wallNear(play, *rows, news.everybodys.all);
        if (news.won.length && !play.finish.runs)
        {
            last = gainsOf(*rows, news.won[0], last.number + 1);
            news.won = news.won[1 .. $];
        }
        all.gains = last;
    }

    private const(Deeds) shownBy(UnitId id) const
    {
        const unit = online.view.number(id) in online.client.world.units;
        return unit ? unit.shown : Deeds.init;
    }

    private TooltipView pointedAt(Play play, const DeedRows rows)
    {
        const at = play.presentation.hud.pointerPosition, view = &play.presentation.displayed;
        if (isNaN(at[0]) || !(view.size[0] > 0) || play.presentation.hud.spotAt(at[0], at[1]))
            return TooltipView.init;
        const who = view.at(at[0] / view.size[0] * 2 - 1, 1 - at[1] / view.size[1] * 2, play.world);
        if (!who)
            return TooltipView.init;
        const shown = shownBy(who);
        return shown.title && !play.world.unit(who).inCombat
            ? rows.told(online.client.world.units[online.view.number(who)].name, shown.title, shown.vow, shown.friends, shareOf(online.client.deeds.everybodys.shares, shown)) : TooltipView.init;
    }

    /// Those with a title, gold before plain. A plain title is not said.
    private EntranceView[] entrances(Play play, const DeedRows rows)
    {
        EntranceView[] golden, plain;
        foreach (ref unit; play.world.units)
        {
            const shown = shownBy(unit.id), title = rows.titleOf(shown.title);
            if (!title.length)
                continue;
            const name = online.client.world.units[online.view.number(unit.id)].name;
            if (shown.vow)
                golden ~= EntranceView(name, title, true, rows.signOf(shown.vow));
            else
                plain ~= EntranceView(name);
        }
        golden ~= plain;
        return golden[0 .. golden.length > 4 ? 4 : $];
    }

    private WallView wallNear(Play play, const DeedRows rows, const FirstRow[] first)
    {
        const own = &play.world.unit(play.own);
        foreach (ref wall; rows.walls)
            if (wall.map.value == online.client.world.area.map && first.length
                && hypot(own.body_.position.x - wall.position.x, own.body_.position.y - wall.position.y) <= wall.reach)
            {
                WallView view = {at: wall.position, title: wall.title};
                foreach (ref row; first)
                {
                    string[] names;
                    foreach (ref one; row.names)
                        names ~= one.name;
                    view.lines ~= WallView.Line(rows.formOf(row.mission, row.form), names.length ? names.join(", ") : rows.text(DeedLine.nobody), !names.length);
                }
                return view;
            }
        return WallView.init;
    }
}

package:

void titled(ref NameView view, const DeedRows rows, const Deeds shown)
{
    view.title = rows.titleOf(shown.title);
    view.golden = shown.vow != 0;
    view.sign = rows.signOf(shown.vow);
}

/// How many people of a thousand have what is shown, in gold if it is gold.
uint shareOf(const DeedShare[] all, const Deeds shown)
{
    foreach (ref one; all)
        if (one.deed == Deed(shown.vow ? DeedKind.golden : DeedKind.title, shown.title))
            return one.ofThousand;
    return 0;
}

SealView[] sealsOf(const DeedRows rows, const FormRow[] all, uint mission)
{
    SealView[] seals;
    foreach (ref row; all)
        if (mission && row.mission == mission)
        {
            const name = rows.formOf(mission, row.form);
            const line = row.isWon ? DeedLine.sealWon : row.isOpen ? DeedLine.sealOpen : DeedLine.sealShut;
            seals ~= SealView(row.form, row.isOpen, row.isWon, rows.text(line).replace("{form}", name).replace("{before}", rows.formOf(mission, rows.openerOf(mission, row.form))));
        }
    return seals;
}

ShowView[] showsOf(const DeedRows rows, const FormsKnown own, const Deeds now)
{
    ShowView[] all;
    foreach (ref row; own.titles)
    {
        const name = rows.titleOf(row.title);
        if (!name.length)
            continue;
        const worn = now.title == row.title;
        if (!row.vows.length)
            all ~= ShowView(ShowView.Kind.title, row.title, 0, name, worn);
        foreach (ref vow; row.vows)     // whoever has it in gold wears it in gold
        {
            const said = rows.vowOf(vow.vow);
            all ~= ShowView(ShowView.Kind.title, row.title, vow.vow, said.length ? name ~ ", " ~ said : name, worn && now.vow == vow.vow, true);
        }
    }
    foreach (ref one; own.owned)
        if (one.kind == DeedKind.shadow)
            all ~= ShowView(ShowView.Kind.shadow, one.what, 0, rows.text(DeedLine.showShadow), now.shadow == one.what);
        else if (one.kind == DeedKind.sign)
            all ~= ShowView(ShowView.Kind.sign, one.what, 0, rows.text(DeedLine.showSign), now.sign == one.what);
    return all;
}

/// All that they show from now on: what they showed, changed by each wish in turn.
ChooseDeeds chosen(const Deeds now, const ShowView[] wishes)
{
    auto all = ChooseDeeds(now.title, now.vow, now.shadow, now.sign);
    foreach (ref wish; wishes)
    {
        const what = wish.chosen ? wish.what : 0;
        final switch (wish.kind)
        {
        case ShowView.Kind.title:
            all.title = what;
            all.vow = wish.chosen ? wish.vow : 0;
            break;
        case ShowView.Kind.shadow:
            all.shadow = what;
            break;
        case ShowView.Kind.sign:
            all.sign = what;
            break;
        }
    }
    return all;
}

GainsView gainsOf(const DeedRows rows, const FormWon told, uint number)
{
    const form = rows.formOf(told.mission, told.form);
    GainsView view = {number: number, title: rows.text(told.isWon ? DeedLine.won : DeedLine.lost).replace("{form}", form), great: told.isFirst || told.isBest};
    void line(DeedLine which, string marker = null, string value = null)
    {
        auto said = rows.text(which).replace("{form}", form);
        view.lines ~= marker.length ? said.replace(marker, value) : said;
    }
    if (told.isFirst)
        line(DeedLine.first);
    if (told.isBest)
        line(DeedLine.fastest);
    bool gold;
    foreach (ref one; told.gained)
    {
        if (one.kind == DeedKind.golden)
        {
            gold = view.great = true;
            line(DeedLine.golden, "{what}", rows.titleOf(one.what));
        }
        else if (one.kind == DeedKind.shadow)
            line(DeedLine.shadow);
        else if (one.kind == DeedKind.sign)
            line(DeedLine.sign);
    }
    foreach (ref one; told.gained)
        if (one.kind == DeedKind.title && !gold)
            line(DeedLine.title, "{what}", rows.titleOf(one.what));
    if (told.isWon && told.tookMs)
        line(DeedLine.took, "{time}", format("%d:%02d", told.tookMs / 60_000, told.tookMs / 1000 % 60));
    if (told.marks)
        line(DeedLine.marks, "{count}", told.marks.to!string);
    if (told.forHelping)
        line(DeedLine.helping, "{count}", told.forHelping.to!string);
    return view;
}

version (unittest) private DeedRows three()
{
    import engine.game.defs : TalentId;
    import std.traits : EnumMembers;

    DeedRows rows = {titles: [TitleDef(1, "Taught by the Sea", "Beat the Sea's Last Form")], signs: [VowSignDef(1, TalentId(9), "Bare Vow", "bare", "without ever using a defence")],
        forms: [FormWords(4, 1, "First Form"), FormWords(4, 2, "True Form", 1), FormWords(4, 3, "Last Form", 2)]};
    DeedTextDef[] texts;
    foreach (line; EnumMembers!DeedLine)
        texts ~= DeedTextDef(line + 1, line, line == DeedLine.sealShut ? "{form} after {before}" : line == DeedLine.took ? "In {time}" : line == DeedLine.marks ? "{count} marks of {form}" : text(line));
    rows.texts = texts;
    return rows;
}

unittest // the first is won, the second is open, and the third says what opens it. Another mission has no seals
{
    const all = [FormRow(4, 1, true, true), FormRow(4, 2, true), FormRow(4, 3)];
    const seals = sealsOf(three, all, 4);
    assert(seals.length == 3 && seals[0].won && seals[1].open && !seals[1].won && !seals[2].open && seals[2].says == "Last Form after True Form");
    assert(!sealsOf(three, all, 5).length && !sealsOf(three, all, 0).length);
}

unittest // a click on one kind leaves the others as they are, and a second one takes it off
{
    const now = Deeds(0, 1, 1, 9, 4, 3, 2, 1, 1);
    alias K = ShowView.Kind;
    assert(chosen(now, [ShowView(K.shadow, 1, 0, null, false)]) == ChooseDeeds(1, 9, 0, 1));
    assert(chosen(now, [ShowView(K.title, 1, 9, null, false)]) == ChooseDeeds(0, 0, 1, 1));
    assert(chosen(Deeds.init, [ShowView(K.title, 1, 9, null, true), ShowView(K.sign, 2, 0, null, true)]) == ChooseDeeds(1, 9, 0, 2));
}

unittest // whoever has it in gold sees one line for each vow, and the one that is worn is chosen
{
    FormsKnown own;
    own.titles = [TitleRow(1, 4, 3, 2, [VowRow(9, 2), VowRow(8, 0)])];
    own.owned = [Deed(DeedKind.shadow, 1), Deed(DeedKind.spirit, 5)];
    const all = showsOf(three, own, Deeds(0, 1, 1, 8));
    assert(all.length == 3 && all[0].title == "Taught by the Sea, Bare Vow" && !all[0].chosen && all[1].chosen && all[1].golden && all[2].kind == ShowView.Kind.shadow);
}

unittest // 312,400 ms are 5:12. Gold is said and not the plain title beside it, and a lost fight says only its marks
{
    FormWon won = {mission: 4, form: 3, isWon: true, tookMs: 312_400, marks: 5, vows: [9], gained: [Deed(DeedKind.title, 1), Deed(DeedKind.golden, 1)]};
    const all = gainsOf(three, won, 7);
    assert(all.number == 7 && all.great && all.lines == ["golden", "In 5:12", "5 marks of Last Form"]);
    const lost = gainsOf(three, FormWon(4, 2, false, 0, 1), 8);
    assert(lost.title == "lost" && !lost.great && lost.lines == ["1 marks of True Form"]);
    assert(shareOf([DeedShare(Deed(DeedKind.title, 1), 40), DeedShare(Deed(DeedKind.golden, 1), 3)], Deeds(0, 1, 1, 9)) == 3);
}
