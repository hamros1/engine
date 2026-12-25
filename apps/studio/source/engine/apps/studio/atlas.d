/// The maps of a set by their numbers. What a map looks like is loaded when somebody first comes there.
module engine.apps.studio.atlas;

import engine.apps.studio.scenery : placeOf, SceneryTables;
import engine.apps.studio.world : Place, showCollision, skyOf;
import engine.assets.content : Content;
import engine.assets.files : FileSource;
import engine.client.online : Online;
import engine.game.collision : CollisionMap;
import engine.core.math : Vec3;
import engine.game.mapdata : buildCollision, MapTables, standingAt;
import engine.render.renderer : Renderer;
import engine.scene.frame : Frame;
import engine.server.arearows : AreaEntry, AreaTables;
import std.algorithm : countUntil, map;
import std.array : array;

final class Atlas
{
    private Renderer renderer;
    private FileSource files;
    private const Content content;
    private const string[] names;
    private const AreaTables rows;
    private CollisionMap[uint] solids;
    private Place[uint] places;
    private bool covered;           /// the screen is dark, and the next picture may take its time

    this(Renderer renderer, FileSource files, const Content content)
    {
        this.renderer = renderer;
        this.files = files;
        this.content = content;
        names = content.namesIn("maps");
        rows = content.load!AreaTables;
    }

    /// The map of this area, for a fight without a server.
    Place fieldOf(string area)
    {
        const row = rows.areas[content.namesIn("areas").countUntil(area)];
        auto place = placeAt(row.map.value);
        foreach (ref objective; rows.objectives)
            if (objective.mode == row.mode)
            {
                const marks = at(row.map.value).load!MapTables;
                place.mode = row.mode;
                place.held = standingAt(marks, objective.place).position;
                place.starts = row.starts.map!(start => standingAt(marks, start)).array;
            }
        return place;
    }

    CollisionMap collisionOf(uint number)
    {
        if (auto known = number in solids)
            return *known;
        return solids[number] = buildCollision(at(number).load!MapTables);
    }

    Place placeAt(uint number)
    {
        if (auto known = number in places)
            return *known;
        const scene = at(number).load!SceneryTables;
        auto place = scene.scenery.length || scene.things.length ? placeOf(renderer, files, collisionOf(number), scene)
            : showCollision(renderer, collisionOf(number));
        if (!scene.daylight.length)
            place.sky = skyOf(files);
        return places[number] = place;
    }

    /// Where people log in, and how somebody stands there.
    Place entrance(out Vec3 feet, out float facing)
    {
        foreach (ref row; rows.areas)
            foreach (ref kind; rows.kinds)
                if (kind.id == row.kind && kind.entry == AreaEntry.login)
                {
                    const body_ = standingAt(at(row.map.value).load!MapTables, row.starts[0]);
                    feet = body_.position;
                    facing = body_.facing;
                    return placeAt(row.map.value);
                }
        throw new Exception("there is no area to log in to");
    }

    /// The server has put the player somewhere else: the screen goes dark, the place is loaded, and the server hears that the player is there. As in
    /// WoW, Client.cpp, LoadNewWorld: the answer comes only after loading.
    void follow(Online online, ref Place place, ref Frame frame)
    {
        const number = online.arriving;
        if (!number)
        {
            covered = false;
            return;
        }
        if (!covered)
        {
            covered = true;
            return;
        }
        place = placeAt(number);
        frame.sky = place.sky;
        covered = false;
        online.arrived();
    }

    private Content at(uint number) const
    {
        const row = rows.maps.countUntil!(map => map.id.value == number);
        if (row < 0)
            throw new Exception("the server names a map that is not in `maps`");
        return content.at(names[row]);
    }
}
