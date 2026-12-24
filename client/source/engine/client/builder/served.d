/// A world that lives on a server. What one does is shown at once, and taken back if the server refuses it.
module engine.client.builder.served;

import engine.client.builder.site : Blueprint, Site, SiteNews;
import engine.client.worldnews : WorldNews;
import engine.core.placing : NumberedPiece, Piece;
import engine.game.builtmap : BuildChange;
import engine.protocol.worlds;
import std.algorithm : canFind, countUntil, map, remove, sort;
import std.array : array;
import std.sumtype : match, SumType;

/// What goes to the server.
alias BuildWish = SumType!(PlacePieces, ChangePieces, RemovePieces, Undo, Redo, SetMood, SetRights, SaveBlueprint);

final class ServedSite : Site
{
    /// Sent, and not answered yet.
    private static struct Waiting
    {
        uint request;
        BuildChange change;             /// as it is shown until then. New pieces have numbers from the top down
        bool fresh;                     /// they are new
    }

    private enum uint firstOwn = 0xFFFF_0000;       /// no server gives so many numbers

    private void delegate(BuildWish) send;
    private NumberedPiece[] told;                   /// by number, as the server says
    private NumberedPiece[] shown;
    private Waiting[] waiting;
    private SiteNews news;
    private Blueprint[] kept;
    private uint requests, given;
    private uint mood_;
    WorldBegins world;
    WorldRights rights;

    this(void delegate(BuildWish) send)
    {
        this.send = send;
    }

    /// So many blueprints one can keep, as the rows say.
    void makeRoom(size_t blueprints)
    {
        if (kept.length < blueprints)
            kept.length = blueprints;
    }

    const(NumberedPiece)[] pieces() const { return shown; }
    bool mayBuild() const { return rights.yours >= WorldRight.build; }
    bool owns() const { return rights.yours == WorldRight.own; }
    uint mood() const { return mood_; }
    void setMood(uint mood) { send(BuildWish(SetMood(mood))); }
    const(Blueprint)[] blueprints() const { return kept; }

    /// One is somewhere else, and may do nothing here any more.
    void leave() { rights = WorldRights.init; }

    void setRights(SetRights wish) { send(BuildWish(wish)); }

    uint[] place(const Piece[] group)
    {
        Waiting one = {request: ++requests, fresh: true};
        foreach (ref piece; group)
            one.change.pieces ~= NumberedPiece(firstOwn + given++, piece);
        send(BuildWish(PlacePieces(one.request, group.dup)));
        wait(one);
        return one.change.pieces.map!(piece => piece.number).array;
    }

    void change(const NumberedPiece[] group)
    {
        if (group.canFind!(one => one.number >= firstOwn))
            return;                                 // the server has not said yet what it is called
        Waiting one = {request: ++requests, change: BuildChange(group.dup)};
        send(BuildWish(ChangePieces(one.request, group.dup)));
        wait(one);
    }

    void remove(const uint[] numbers)
    {
        if (numbers.canFind!(number => number >= firstOwn))
            return;
        Waiting one = {request: ++requests, change: BuildChange(null, numbers.dup)};
        send(BuildWish(RemovePieces(one.request, numbers.dup)));
        wait(one);
    }

    void undo() { send(BuildWish(Undo(++requests))); }
    void redo() { send(BuildWish(Redo(++requests))); }

    void keep(size_t place, string name, const uint[] numbers)
    {
        send(BuildWish(SaveBlueprint(cast(ubyte)(place + 1), name, numbers.dup)));
    }

    SiteNews take()
    {
        auto all = news;
        news = SiteNews.init;
        return all;
    }

    /// In the order in which they came.
    void hear(const WorldNews what)
    {
        what.match!(
            (const WorldBegins m) {
                BuildChange gone = {gone: told.map!(one => one.number).array};
                news = SiteNews.init;
                news.changes = [gone];
                told = null;
                waiting = null;
                rights = WorldRights(m.yours);
                world = m;
                mood_ = m.mood;
            },
            (const WorldPieces m) { apply(BuildChange(m.pieces.dup)); },
            (const PiecesChanged m) {
                const at = m.request ? waiting.countUntil!(one => one.request == m.request) : -1;
                if (at >= 0)
                {
                    if (waiting[at].fresh)
                        foreach (i, ref one; m.pieces)
                            news.renumbered ~= [waiting[at].change.pieces[i].number, one.number];
                    waiting = waiting.remove(at);
                }
                apply(BuildChange(m.pieces.dup, m.gone.dup));
            },
            (const BuildRefused m) {
                waiting = waiting.remove!(one => one.request == m.request && m.request);
                news.refused ~= m.why;
            },
            (const WorldRights m) { rights = WorldRights(m.yours, m.visitors, m.named.dup); },
            (const SetMood m) { mood_ = m.mood; },
            (const Blueprints m) {
                makeRoom(m.place);
                if (m.place)
                    kept[m.place - 1] = Blueprint(m.name, m.pieces.dup);
            },
        );
        show();
    }

    private void apply(BuildChange change)
    {
        put(told, change);
        news.changes ~= change;
    }

    private void wait(Waiting one)
    {
        waiting ~= one;
        show();
    }

    /// What the server says, and over it everything that it has not answered.
    private void show()
    {
        shown = told.dup;
        foreach (ref one; waiting)
            put(shown, one.change);
    }

    private static void put(ref NumberedPiece[] all, const BuildChange change)
    {
        bool grew;
        foreach (ref one; change.pieces)
        {
            const at = all.countUntil!((ref const old) => old.number == one.number);
            if (at >= 0)
                all[at] = one;
            else
            {
                all ~= one;
                grew = true;
            }
        }
        if (change.gone.length)
            all = all.remove!(one => change.gone.canFind(one.number));
        if (grew)
            all.sort!((a, b) => a.number < b.number);
    }
}

unittest // A piece is there at once. The server calls it 5. Then a change is refused, and it is as it was
{
    BuildWish[] sent;
    auto site = new ServedSite((wish) { sent ~= wish; });
    site.hear(WorldNews(WorldBegins(1, "Bo", WorldRight.build, 2, 1, 1000)));
    site.hear(WorldNews(WorldPieces(true, [NumberedPiece(4, Piece(1))])));
    assert(site.mayBuild && !site.owns && site.mood == 2 && site.pieces.length == 1);
    const own = site.place([Piece(7)]);
    assert(site.pieces.length == 2 && site.pieces[1].number == own[0] && sent.length == 1);
    site.change([NumberedPiece(own[0], Piece(7))]);         // it has no number there yet
    assert(sent.length == 1);
    site.take();
    site.hear(WorldNews(PiecesChanged(2, 1, 1, [NumberedPiece(5, Piece(7))])));
    const news = site.take();
    assert(news.renumbered == [[own[0], 5]] && site.pieces.length == 2 && site.pieces[1].number == 5);
    site.change([NumberedPiece(5, Piece(7, colour: 3))]);
    assert(site.pieces[1].piece.colour == 3);
    site.hear(WorldNews(BuildRefused(2, BuildRefusal.tooFast)));
    assert(site.pieces[1].piece.colour == 0 && site.take().refused == [BuildRefusal.tooFast]);
}

unittest // Somebody else removes a piece while one's own change of it is on its way
{
    auto site = new ServedSite((wish) {});
    site.hear(WorldNews(WorldBegins(1, "Bo", WorldRight.build, 1, 1, 1000)));
    site.hear(WorldNews(WorldPieces(true, [NumberedPiece(4, Piece(1))])));
    site.remove([4]);
    assert(!site.pieces.length);
    site.hear(WorldNews(PiecesChanged(2, 9, 0, null, [4])));
    site.hear(WorldNews(BuildRefused(1, BuildRefusal.unknownPiece)));
    assert(!site.pieces.length);
}
