/// The world that one builds in, as the tool sees it: the same whether it lives on a server or only in this program.
module engine.client.builder.site;

import engine.core.placing : NumberedPiece, Piece;
import engine.game.building : Building, BuildFault;
import engine.game.builtmap : BuildChange;
import engine.game.worldrows : WorldTables;
import engine.protocol.worlds : BuildRefusal;

struct Blueprint
{
    string name;
    const(Piece)[] pieces;          /// around 0. None: the place is empty
}

/// What has happened since the tool last asked.
struct SiteNews
{
    BuildChange[] changes;          /// for whoever draws and whoever walks there
    uint[2][] renumbered;           /// a piece that was shown at once has got its real number
    BuildRefusal[] refused;
    uint[] rises;                   /// what has come several at once, in its order. What was there before one came is not of it
    bool begun;                     /// one has come into a world: nothing from before is chosen or held any more
}

interface Site
{
    /// Everything as it is to be shown now, by number.
    const(NumberedPiece)[] pieces() const;
    bool mayBuild() const;
    bool owns() const;
    uint mood() const;
    void setMood(uint mood);
    /// Gives the numbers that they have for now, in the same order, or none when it is refused at once.
    uint[] place(const Piece[] group);
    void change(const NumberedPiece[] group);
    void remove(const uint[] numbers);
    void undo();
    void redo();
    const(Blueprint)[] blueprints() const;
    /// The place counts from 0. Without numbers it becomes empty.
    void keep(size_t place, string name, const uint[] numbers);
    SiteNews take();
}

/// A world in this program only, by the same rules as on the server. It is gone when the program ends.
final class AloneSite : Site
{
    private Building building;
    private SiteNews news;
    private Blueprint[] kept;
    private uint mood_ = 1;
    private enum ulong self = 1;

    this(const WorldTables rows)
    {
        building = new Building(rows, null, 0);
        kept.length = rows.rules[0].blueprints;
    }

    const(NumberedPiece)[] pieces() const { return building.pieces; }
    bool mayBuild() const { return true; }
    bool owns() const { return true; }
    uint mood() const { return mood_; }
    void setMood(uint mood) { mood_ = mood; }
    const(Blueprint)[] blueprints() const { return kept; }

    uint[] place(const Piece[] group)
    {
        BuildChange change;
        if (!done(building.place(self, group, change), change))
            return null;
        uint[] numbers;
        foreach (ref one; change.pieces)
            numbers ~= one.number;
        if (numbers.length > 1)
            news.rises ~= numbers;
        return numbers;
    }

    void change(const NumberedPiece[] group)
    {
        BuildChange change;
        done(building.change(self, group, change), change);
    }

    void remove(const uint[] numbers)
    {
        BuildChange change;
        done(building.remove(self, numbers, change), change);
    }

    void undo()
    {
        BuildChange change;
        done(building.undo(self, change), change);
    }

    void redo()
    {
        BuildChange change;
        done(building.redo(self, change), change);
    }

    void keep(size_t place, string name, const uint[] numbers)
    {
        kept[place] = numbers.length ? Blueprint(name, building.together(numbers)) : Blueprint.init;
    }

    SiteNews take()
    {
        auto all = news;
        news = SiteNews.init;
        return all;
    }

    private bool done(BuildFault fault, BuildChange change)
    {
        if (fault)
            news.refused ~= refusalOf(fault);
        else
            news.changes ~= change;
        return !fault;
    }
}

/// In the words of the server.
package BuildRefusal refusalOf(BuildFault fault)
{
    final switch (fault)
    {
    case BuildFault.none: assert(0);
    case BuildFault.tooManyPieces: return BuildRefusal.tooManyPieces;
    case BuildFault.unknownThing: return BuildRefusal.unknownThing;
    case BuildFault.outside: return BuildRefusal.outside;
    case BuildFault.badSize: return BuildRefusal.badSize;
    case BuildFault.unknownPiece: return BuildRefusal.unknownPiece;
    case BuildFault.nothing: return BuildRefusal.nothing;
    case BuildFault.changedSince: return BuildRefusal.changedSince;
    case BuildFault.tooMuchSolid: return BuildRefusal.tooMuchSolid;
    case BuildFault.tooCrowded: return BuildRefusal.tooCrowded;
    }
}
