/// A world that lives on a server. What one does is shown at once, and taken back if the server refuses it.
module engine.client.builder.served;

import engine.client.builder.site : Blueprint, Site, SiteNews;
import engine.client.worldnews : WorldNews;
import engine.core.placing : NumberedPiece, Piece;
import engine.game.builtmap : BuildChange;
import engine.protocol.worlds;
import std.algorithm : canFind, countUntil, filter, map, remove, sort;
import std.array : array;
import std.sumtype : match, SumType;

/// What goes to the server.
alias BuildWish = SumType!(PlacePieces, ChangePieces, RemovePieces, Undo, Redo, SetMood, SetRights, SaveBlueprint);

final class ServedSite : Site
{
    private enum Does : ubyte { place, change, remove, undo, redo }

    /// Not answered yet.
    private static struct Waiting
    {
        uint request;
        Does does;
        BuildChange change;             /// as it is shown until then. New pieces have numbers from the top down
        string whose;                   /// step is undone. None: one's own
        bool isSent;                    /// what is about a new piece waits until the server has said its number, and everything after it too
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
        BuildChange change;
        foreach (ref piece; group)
            change.pieces ~= NumberedPiece(firstOwn + given++, piece);
        wait(Does.place, change);
        auto numbers = change.pieces.map!(piece => piece.number).array;
        if (numbers.length > 1)
            news.rises ~= numbers;
        return numbers;
    }

    void change(const NumberedPiece[] group) { wait(Does.change, BuildChange(group.dup)); }
    void remove(const uint[] numbers) { wait(Does.remove, BuildChange(null, numbers.dup)); }
    void undo() { wait(Does.undo, BuildChange.init); }
    void redo() { wait(Does.redo, BuildChange.init); }

    /// Everything that somebody of rights.guests did, by the owner.
    void undoOf(string name) { wait(Does.undo, BuildChange.init, name); }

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
                news = SiteNews(news.changes ~ gone);       // those before it stay: whoever walks there has not heard them yet
                news.begun = true;
                told = null;
                waiting = null;
                rights = WorldRights(m.yours);
                world = m;
                mood_ = m.mood;
            },
            (const WorldPieces m) { apply(BuildChange(m.pieces.dup)); },
            (const PiecesChanged m) {
                const at = m.request ? waiting.countUntil!(one => one.request == m.request) : -1;
                const isNew = at < 0 || waiting[at].does != Does.place;     // or it has risen already
                if (at >= 0)
                {
                    const own = waiting[at];
                    waiting = waiting.remove(at);
                    if (own.does == Does.place)
                        foreach (i, ref one; m.pieces)
                            renumber(own.change.pieces[i].number, one.number);
                }
                if (isNew)
                {
                    auto fresh = m.pieces.map!(one => one.number).filter!(number => !told.canFind!(old => old.number == number)).array;
                    if (fresh.length > 1)
                        news.rises ~= fresh;
                }
                apply(BuildChange(m.pieces.dup, m.gone.dup));
                sendOn();
            },
            (const BuildRefused m) {
                const at = m.request ? waiting.countUntil!(one => one.request == m.request) : -1;
                if (at >= 0)
                {
                    const own = waiting[at];
                    waiting = waiting.remove(at);
                    if (own.does == Does.place)
                        forget(own.change.pieces.map!(one => one.number).array);
                    sendOn();
                }
                news.refused ~= m.why;
            },
            (const WorldRights m) { rights = WorldRights(m.yours, m.visitors, m.named.dup, m.guests.dup); },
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

    private void wait(Does does, BuildChange change, string whose = null)
    {
        waiting ~= Waiting(++requests, does, change, whose);
        sendOn();
        show();
    }

    /// Everything that the server can understand by now, in the order in which it was done.
    private void sendOn()
    {
        foreach (ref one; waiting)
        {
            if (one.isSent)
                continue;
            if (one.does != Does.place && (one.change.pieces.canFind!(piece => piece.number >= firstOwn) || one.change.gone.canFind!(number => number >= firstOwn)))
                return;
            one.isSent = true;
            final switch (one.does)
            {
            case Does.place: send(BuildWish(PlacePieces(one.request, one.change.pieces.map!(piece => piece.piece).array))); break;
            case Does.change: send(BuildWish(ChangePieces(one.request, one.change.pieces))); break;
            case Does.remove: send(BuildWish(RemovePieces(one.request, one.change.gone))); break;
            case Does.undo: send(BuildWish(Undo(one.request, one.whose))); break;
            case Does.redo: send(BuildWish(Redo(one.request))); break;
            }
        }
    }

    private void renumber(uint old, uint now)
    {
        news.renumbered ~= [old, now];
        foreach (ref one; waiting)
        {
            foreach (ref piece; one.change.pieces)
                if (piece.number == old)
                    piece.number = now;
            foreach (ref number; one.change.gone)
                if (number == old)
                    number = now;
        }
    }

    /// What was refused was never there, so nothing can be done to it.
    private void forget(const uint[] numbers)
    {
        foreach (ref one; waiting)
        {
            one.change.pieces = one.change.pieces.filter!(piece => !numbers.canFind(piece.number)).array;
            one.change.gone = one.change.gone.filter!(number => !numbers.canFind(number)).array;
        }
        waiting = waiting.remove!(one => (one.does == Does.change || one.does == Does.remove) && !one.change.pieces.length && !one.change.gone.length);
    }

    /// What the server says, and over it everything that it has not answered.
    private void show()
    {
        shown = told.dup;
        foreach (ref one; waiting)
            if (one.does == Does.change)            // somebody else may have removed a piece of it meanwhile
                put(shown, BuildChange(one.change.pieces.filter!(piece => shown.canFind!(old => old.number == piece.number)).array));
            else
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
    site.change([NumberedPiece(own[0], Piece(7, colour: 2))]);         // it has no number there yet, so this waits, and the step back after it
    site.undo();
    assert(sent.length == 1 && site.pieces[1].piece.colour == 2);
    site.take();
    site.hear(WorldNews(PiecesChanged(2, 1, 1, [NumberedPiece(5, Piece(7))])));
    const news = site.take();
    assert(news.renumbered == [[own[0], 5]] && site.pieces.length == 2 && site.pieces[1].number == 5);
    assert(sent.length == 3 && sent[1] == BuildWish(ChangePieces(2, [NumberedPiece(5, Piece(7, colour: 2))])) && sent[2] == BuildWish(Undo(3)));
    site.hear(WorldNews(PiecesChanged(3, 1, 2, [NumberedPiece(5, Piece(7, colour: 2))])));
    site.hear(WorldNews(PiecesChanged(4, 1, 3, [NumberedPiece(5, Piece(7))])));
    assert(site.pieces[1].piece.colour == 0);
    site.change([NumberedPiece(5, Piece(7, colour: 3))]);
    assert(site.pieces[1].piece.colour == 3);
    site.hear(WorldNews(BuildRefused(4, BuildRefusal.tooFast)));
    assert(site.pieces[1].piece.colour == 0 && site.take().refused == [BuildRefusal.tooFast]);
    // Of a new piece that is refused nothing is left, and nothing more is asked about it
    const lost = site.place([Piece(9)]);
    site.remove([lost[0]]);
    site.hear(WorldNews(BuildRefused(5, BuildRefusal.outside)));
    assert(site.pieces.length == 2 && sent.length == 5);
}

unittest // Two changes that nobody has shown yet, and then one comes anew: all of it is told, in order
{
    auto site = new ServedSite((wish) {});
    site.hear(WorldNews(WorldBegins(1, "Bo", WorldRight.own, 1, 2, 1000)));
    site.hear(WorldNews(WorldPieces(true, [NumberedPiece(4, Piece(1)), NumberedPiece(5, Piece(1))])));
    site.take();
    site.hear(WorldNews(PiecesChanged(2, 9, 0, null, [4])));
    site.hear(WorldNews(PiecesChanged(3, 9, 0, [NumberedPiece(5, Piece(1, colour: 3))])));
    site.hear(WorldNews(WorldBegins(9, "Bo", WorldRight.own, 1, 0, 1000)));
    const news = site.take();
    assert(news.begun && news.changes.length == 3 && news.changes[0].gone == [4] && news.changes[2].gone == [5]);
}

unittest // The owner undoes what a guest did, by name, and the answer comes in two parts. A piece that somebody removes does not come back because one was moving it
{
    BuildWish[] sent;
    auto site = new ServedSite((wish) { sent ~= wish; });
    site.hear(WorldNews(WorldBegins(1, "Bo", WorldRight.own, 1, 1, 1000)));
    site.hear(WorldNews(WorldPieces(true, [NumberedPiece(4, Piece(1)), NumberedPiece(6, Piece(1)), NumberedPiece(7, Piece(1))])));
    site.undoOf("Akari");
    assert(sent == [BuildWish(Undo(1, "Akari"))]);
    site.hear(WorldNews(PiecesChanged(1, 1, 1, null, [6])));
    site.hear(WorldNews(PiecesChanged(1, 1, 1, null, [7])));
    assert(site.pieces == [NumberedPiece(4, Piece(1))]);
    site.change([NumberedPiece(4, Piece(1, colour: 5))]);
    site.hear(WorldNews(PiecesChanged(2, 9, 0, null, [4])));
    assert(!site.pieces.length);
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
