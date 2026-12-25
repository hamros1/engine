/// What is kept of the worlds that players build. Asked for in the same way as everything else of a player, one after the other.
module engine.server.characters.worlds;

import engine.core.placing : NumberedPiece, Piece, Placing;
import engine.game.building : Right, Visitors;
import engine.game.guestwork : GuestTouch;
import engine.store : Database, Rows, StoreException, Trouble;
import std.algorithm : map, sort, uniq;
import std.array : array, join;
import std.conv : text;
import std.range : chain;

/// A friend with a right of their own.
struct NamedAccount
{
    ulong account;
    Right right;
}

/// A guest who has built, a friend or not.
struct GuestAccount
{
    ulong account;
    string name;
}

struct Blueprint
{
    ubyte place;                    /// from 1
    string name;
    const(Piece)[] pieces;          /// none: there is nothing in this place
}

/// All that belongs to a world besides its pieces.
struct WorldState
{
    uint mood;
    uint last;                      /// number given to a piece
    Visitors visitors = Visitors.friends;
    const(NamedAccount)[] named;    /// by account
}

struct WorldAsk
{
    enum Kind : ubyte
    {
        look,                       /// the whole world of this owner. Without a row it is new
        rights,                     /// only its state, to know who may come
        keep,                       /// whole steps of building, and the state. The second time nothing changes
        blueprints,                 /// all of this account
        keepBlueprint,
    }

    Kind kind;
    ulong owner;                    /// or whose blueprint it is: the number at auth
    WorldState state;
    const(NumberedPiece)[] pieces;  /// new or changed, as they are now
    const(uint)[] gone;
    const(GuestTouch)[] touches;    /// all that is known of guests about these pieces, those gone too
    Blueprint blueprint;
}

struct WorldAnswer
{
    bool isNew;                     /// for look: nobody has ever built there
    WorldState state;
    const(NumberedPiece)[] pieces;  /// by number
    const(GuestTouch)[] touches;    /// by number and level
    const(GuestAccount)[] guests;   /// those in touches, by account
    const(Blueprint)[] blueprints;  /// by place
}

/// For the log, when it was never answered.
string lossOfWorld(const WorldAsk ask) @safe
{
    final switch (ask.kind)
    {
    case WorldAsk.Kind.look:
    case WorldAsk.Kind.rights:
    case WorldAsk.Kind.blueprints:
        return null;
    case WorldAsk.Kind.keep:
        return text("in the world of account ", ask.owner, " ", ask.pieces.length, " pieces changed and ", ask.gone.length, " removed");
    case WorldAsk.Kind.keepBlueprint:
        return text("blueprint ", ask.blueprint.place, " of account ", ask.owner);
    }
}

/// Gone when the server stops.
package struct WorldMemory
{
    private static struct Kept
    {
        WorldState state;
        Piece[uint] pieces;
        GuestTouch[][uint] touches;
    }

    private Kept[ulong] worlds;
    private Blueprint[ubyte][ulong] prints;

    WorldAnswer answer(const WorldAsk ask, scope string delegate(ulong) nameOf)
    {
        WorldAnswer answer;
        final switch (ask.kind)
        {
        case WorldAsk.Kind.look:
        case WorldAsk.Kind.rights:
            auto world = ask.owner in worlds;
            answer.isNew = !world;
            if (!world)
                break;
            answer.state = world.state;
            if (ask.kind == WorldAsk.Kind.rights)
                break;
            answer.touches = world.touches.byValue.join.sort!((a, b) => a.number != b.number ? a.number < b.number : a.level < b.level).array;
            answer.guests = answer.touches.map!(one => ulong(one.guest)).array.sort.uniq.map!(guest => GuestAccount(guest, nameOf(guest))).array;
            answer.pieces = world.pieces.byKeyValue.map!(one => NumberedPiece(one.key, one.value)).array.sort!((a, b) => a.number < b.number).array;
            break;
        case WorldAsk.Kind.keep:
            auto world = &worlds.require(ask.owner);
            world.state = ask.state;
            foreach (number; ask.gone)
                world.pieces.remove(number);
            foreach (ref one; ask.pieces)
                world.pieces[one.number] = one.piece;
            foreach (number; chain(ask.gone, ask.pieces.map!(one => one.number)))
                world.touches.remove(number);
            foreach (ref one; ask.touches)
                world.touches.require(one.number) ~= one;
            break;
        case WorldAsk.Kind.blueprints:
            answer.blueprints = prints.get(ask.owner, null).byValue.array.sort!((a, b) => a.place < b.place).array;
            break;
        case WorldAsk.Kind.keepBlueprint:
            if (ask.blueprint.pieces.length)
                prints.require(ask.owner)[ask.blueprint.place] = ask.blueprint;
            else
                prints.require(ask.owner).remove(ask.blueprint.place);
            break;
        }
        return answer;
    }
}

private enum pieceColumns = "thing, x, y, z, turn_x, turn_y, turn_z, size, colour, solid";

/// Within the transaction of its request.
package WorldAnswer answerWorld(Database database, const WorldAsk ask)
{
    WorldAnswer answer;
    const own = database.run("select account from players join characters using (account) where auth_account = $1", ask.owner);
    if (!own.length)
        throw new StoreException(Trouble.refused, text("account ", ask.owner, " has no character"));
    const account = own.get!ulong(0, 0);
    final switch (ask.kind)
    {
    case WorldAsk.Kind.look:
    case WorldAsk.Kind.rights:
        const world = database.run("select mood, last_piece, visitors from worlds where account = $1", account);
        answer.isNew = !world.length;
        if (!world.length)
            break;
        answer.state = WorldState(world.get!uint(0, 0), world.get!uint(0, 1), cast(Visitors) world.get!int(0, 2));
        const named = database.run("select auth_account, builds from world_builders b join players p on p.account = b.other where b.account = $1 order by auth_account", account);
        foreach (i; 0 .. named.length)
            answer.state.named ~= NamedAccount(named.get!ulong(i, 0), named.get(i, 1) == "t" ? Right.build : Right.visit);
        if (ask.kind == WorldAsk.Kind.rights)
            break;
        const rows = database.run("select number, " ~ pieceColumns ~ " from world_pieces where account = $1 order by number", account);
        auto pieces = new NumberedPiece[rows.length];
        foreach (i, ref one; pieces)
            one = NumberedPiece(rows.get!uint(i, 0), pieceIn(rows, i, 1));
        answer.pieces = pieces;
        const touches = database.run("select number, level, auth_account, was, " ~ pieceColumns ~ " from world_guest_work w join players p on p.account = w.guest
            where w.account = $1 order by number, level", account);
        auto known = new GuestTouch[touches.length];
        foreach (i, ref one; known)
            one = GuestTouch(touches.get!uint(i, 0), touches.get!ubyte(i, 1), touches.get!ulong(i, 2), touches.get(i, 3) == "t", pieceIn(touches, i, 4));
        answer.touches = known;
        const guests = database.run("select distinct auth_account, name from world_guest_work w join players p on p.account = w.guest join characters c on c.account = w.guest
            where w.account = $1 order by auth_account", account);
        foreach (i; 0 .. guests.length)
            answer.guests ~= GuestAccount(guests.get!ulong(i, 0), guests.get(i, 1));
        break;
    case WorldAsk.Kind.keep:
        database.run("insert into worlds (account, mood, visitors, last_piece) values ($1, $2::integer, $3::smallint, $4::bigint)
            on conflict (account) do update set mood = excluded.mood, visitors = excluded.visitors, last_piece = excluded.last_piece, changed_at = now()",
            account, ask.state.mood, cast(int) ask.state.visitors, ask.state.last);
        database.run("delete from world_builders where account = $1", account);
        if (ask.state.named.length)
            database.run("insert into world_builders (account, other, builds) select $1::bigint, p.account, n.builds from unnest($2::bigint[], $3::boolean[]) as n (auth, builds)
                join players p on p.auth_account = n.auth", account, listOf(ask.state.named.map!(one => one.account)), listOf(ask.state.named.map!(one => one.right == Right.build)));
        if (ask.gone.length)
            database.run("delete from world_pieces where account = $1 and number = any($2::bigint[])", account, listOf(ask.gone));
        if (ask.pieces.length)
            keepPieces(database, "insert into world_pieces (account, number, " ~ pieceColumns ~ ") select $1::bigint, * from unnest($2::bigint[], " ~ pieceArrays(3) ~ ")
                on conflict (account, number) do update set thing = excluded.thing, x = excluded.x, y = excluded.y, z = excluded.z, turn_x = excluded.turn_x, turn_y = excluded.turn_y,
                turn_z = excluded.turn_z, size = excluded.size, colour = excluded.colour, solid = excluded.solid",
                account, listOf(ask.pieces.map!(one => one.number)), ask.pieces.map!(one => one.piece).array);
        const touched = chain(ask.gone, ask.pieces.map!(one => one.number)).array;
        if (touched.length)
            database.run("delete from world_guest_work where account = $1 and number = any($2::bigint[])", account, listOf(touched));
        if (ask.touches.length)
            keepPieces(database, "insert into world_guest_work (account, number, level, guest, was, " ~ pieceColumns ~ ") select $1::bigint, number, level, p.account, was, " ~ pieceColumns ~ "
                from unnest($2::bigint[], " ~ pieceArrays(3) ~ ", $13::smallint[], $14::bigint[], $15::boolean[]) as n (number, " ~ pieceColumns ~ ", level, auth, was) join players p on p.auth_account = n.auth",
                account, listOf(ask.touches.map!(one => one.number)), ask.touches.map!(one => one.before).array,
                listOf(ask.touches.map!(one => one.level)), listOf(ask.touches.map!(one => one.guest)), listOf(ask.touches.map!(one => one.was)));
        break;
    case WorldAsk.Kind.blueprints:
        const prints = database.run("select place, name from blueprints where account = $1 order by place", account);
        const rows = database.run("select place, " ~ pieceColumns ~ " from blueprint_pieces where account = $1 order by place, number", account);
        size_t next;
        Blueprint[] all;
        foreach (i; 0 .. prints.length)
        {
            Piece[] pieces;
            const place = prints.get!ubyte(i, 0);
            for (; next < rows.length && rows.get!ubyte(next, 0) == place; next++)
                pieces ~= pieceIn(rows, next, 1);
            all ~= Blueprint(place, prints.get(i, 1), pieces);
        }
        answer.blueprints = all;
        break;
    case WorldAsk.Kind.keepBlueprint:
        const place = ask.blueprint.place;
        database.run("delete from blueprints where account = $1 and place = $2::smallint", account, place);      // its pieces go with it
        if (!ask.blueprint.pieces.length)
            break;
        database.run("insert into blueprints (account, place, name) values ($1, $2::smallint, $3::text)", account, place, ask.blueprint.name);
        keepPieces(database, "insert into blueprint_pieces (account, place, number, " ~ pieceColumns ~ ")
            select $1::bigint, $2::smallint, at, " ~ pieceColumns ~ " from unnest(" ~ pieceArrays(3) ~ ") with ordinality as n (" ~ pieceColumns ~ ", at)", account, text(place), ask.blueprint.pieces);
        break;
    }
    return answer;
}

/// The two first values come before those of the pieces, and the others after them.
private void keepPieces(Others...)(Database database, string sql, ulong account, string second, const Piece[] pieces, Others others)
{
    database.run(sql, account, second, listOf(pieces.map!(one => one.thing)), listOf(pieces.map!(one => one.placing.at[0])), listOf(pieces.map!(one => one.placing.at[1])),
        listOf(pieces.map!(one => one.placing.at[2])), listOf(pieces.map!(one => one.placing.turn[0])), listOf(pieces.map!(one => one.placing.turn[1])),
        listOf(pieces.map!(one => one.placing.turn[2])), listOf(pieces.map!(one => one.placing.size)), listOf(pieces.map!(one => one.colour)), listOf(pieces.map!(one => one.solid)), others);
}

/// The types of pieceColumns as arrays, from this value on.
private string pieceArrays(int first)
{
    static immutable types = ["integer", "integer", "integer", "integer", "smallint", "smallint", "smallint", "integer", "smallint", "boolean"];
    string[] all;
    foreach (i, type; types)
        all ~= text("$", first + i, "::", type, "[]");
    return all.join(", ");
}

private Piece pieceIn(const Rows rows, size_t row, size_t first)
{
    Placing placing = {size: rows.get!ushort(row, first + 7)};
    foreach (i; 0 .. 3)
    {
        placing.at[i] = rows.get!int(row, first + 1 + i);
        placing.turn[i] = rows.get!short(row, first + 4 + i);
    }
    return Piece(rows.get!uint(row, first), placing, rows.get!ubyte(row, first + 8), rows.get(row, first + 9) == "t");
}

/// As PostgreSQL reads an array. Only numbers and yes or no go in, never text of a player.
private string listOf(Range)(Range all)
{
    return "{" ~ all.map!(one => text(one)).join(",") ~ "}";
}
