/// The way into the local server: its two programs, their development certificates, and what is kept between two starts.
module engine.apps.studio.entering;

import engine.apps.studio.tables : LookTables;
import engine.client.entrance : Entrance, Oath, Offered, Outside;
import engine.client.hud : Hud;
import engine.client.online : Online;
import engine.client.view.fighter : Fighter;
import engine.client.view.motions : Motion;
import engine.core.math : Vec3;
import engine.game.collision : CollisionMap;
import engine.game.rules : Rules;
import engine.net : authAlpn, Connection, connectTls, Endpoint, gateAlpn, LinkSimulation, simulate, TlsTrust;
import engine.platform.files : readTextFile;
import engine.platform.securefiles : readPrivateText, writePrivateText;
import engine.protocol.authmessages : Session;
import engine.scene.frame : Camera;
import engine.ui.ui : Ui;

private enum kept = "local/session.txt";
private enum auth = Endpoint("127.0.0.1", 7401);

Entrance entranceOf(Ui ui, const LookTables looks, const Hud hud, const Rules rules, bool loss, const(CollisionMap) delegate(uint) mapOf)
{
    Outside outside = {
        auth: () => connectTls(auth, trustIn("local/auth"), authAlpn),
        gate: (const Session session) {
            auto online = new Online(lineTo(session, loss), session.ticket, rules, mapOf);
            online.loads = true;
            return online;
        },
        keep: (const(ubyte)[] token) => keep(token),
    };
    return new Entrance(ui, offeredBy(looks, rules), oathsOf(looks, rules), outside, keptToken, [hud.colour("grey"), hud.colour("title")], [hud.colour("white"), hud.colour("title")]);
}

/// Without the file one only has to log in again the next time.
private void keep(const(ubyte)[] token)
{
    import std.stdio : stderr;

    try
        writePrivateText(kept, toHex(token));
    catch (Exception problem)
        stderr.writeln("cannot keep the login in ", kept, ": ", problem.msg);
}

private ubyte[] keptToken()
{
    import std.stdio : stderr;

    try
        return fromHex(readPrivateText(kept));
    catch (Exception problem)
        stderr.writeln("cannot read ", kept, ": ", problem.msg);
    return null;
}

/// Every vow that is sworn by itself, with its tooltip, as somebody would read it who stands nowhere. One that is part of a whole choice is chosen with the spirits.
Oath[] oathsOf(const LookTables tables, const Rules rules)
{
    import engine.apps.studio.screen : looksOf;
    import engine.client.tooltips : Tooltips;
    import engine.game.spirits : isPart;
    import engine.game.talents : isVow;
    import engine.game.defs : ModeId;
    import engine.game.unit : Body;
    import engine.game.world : World;

    const looks = looksOf(tables);
    auto world = new World(rules, null, ModeId.init, 1);
    const who = world.spawn(offeredBy(tables, rules)[0].class_, 80, 0, Body());
    auto tooltips = new Tooltips(rules, looks);
    Oath[] all;
    foreach (ref talent; rules.tables.talents)
        if (isVow(rules, talent.id) && !isPart(rules, talent.id))
            all ~= Oath(talent.id, looks.spell(talent.spell).title, tooltips.buttonTooltip(world, who, talent.spell).description);
    return all;
}

/// Whom the computer plays too: our own. A set without any has WoW's.
Offered[] offeredBy(const LookTables looks, const Rules rules)
{
    import std.algorithm : any, sort;

    Offered[] all;
    foreach (ref row; looks.classLooks)
        if (looks.practice.length ? looks.practice.any!(one => one.class_ == row.class_) : !rules.tables.creatures.any!(one => one.class_ == row.class_))
            all ~= Offered(row.class_, row.title);
    all.sort!((a, b) => a.title < b.title);
    return all;
}

/// Looks at somebody who stands there, from the front.
Camera standsBefore(Vec3 feet, float facing)
{
    import std.math : cos, PI, sin;

    Camera camera = {yaw: facing + float(PI), pitch: -0.06f, fieldOfView: 1.0f};
    camera.position = feet - camera.forward * 6.0f + Vec3(0, 0, 1.2f);
    return camera;
}

/// Where in it the idle motion is by now.
float idleShare(const ref Fighter fighter, float seconds)
{
    const length = fighter.motions.entries[Motion.idle].variations[0].length;
    import std.math : fmod;
    return length ? fmod(seconds * 1000, float(length)) / length : 0;
}

private Connection lineTo(const Session session, bool loss)
{
    import engine.core.hash : stableHash;
    import std.algorithm : findSplit;
    import std.conv : to;

    const gate = session.gate.findSplit(":");
    auto link = connectTls(Endpoint(gate[0], gate[2].to!ushort), trustIn("local/server"), gateAlpn);
    // The same delayed line and retry time as the rehearsals, with another seed at each login.
    return loss ? simulate(link, LinkSimulation(100, 0, 2, 100), stableHash(cast(const(char)[]) session.ticket)) : link;
}

private TlsTrust trustIn(string folder)
{
    import std.string : strip;

    return TlsTrust.pin(readTextFile(folder ~ "/fingerprint.txt").strip);
}

private string toHex(const(ubyte)[] bytes)
{
    import std.digest : LetterCase, toHexString;

    return bytes.toHexString!(LetterCase.lower);
}

/// Of anything else than 32 bytes nothing: then one logs in again.
private ubyte[] fromHex(string text)
{
    import std.algorithm : all, map;
    import std.array : array;
    import std.ascii : isHexDigit;
    import std.conv : to;
    import std.range : chunks;
    import std.string : strip;

    const digits = text.strip;
    if (digits.length != 64 || !digits.all!isHexDigit)
        return null;
    ubyte[] bytes;
    foreach (i; 0 .. 32)
        bytes ~= digits[2 * i .. 2 * i + 2].to!ubyte(16);
    return bytes;
}

unittest
{
    ubyte[32] token;
    foreach (i, ref one; token)
        one = cast(ubyte)(i * 8);
    assert(fromHex(toHex(token)) == token && fromHex("") is null && fromHex("zz") is null && toHex(null) == "");
}
