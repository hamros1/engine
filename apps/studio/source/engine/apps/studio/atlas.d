/// The maps of a set by their numbers. What a map looks like is loaded when somebody first comes there.
module engine.apps.studio.atlas;

import engine.apps.studio.porch : EntranceViewDef, EntranceViews;
import engine.apps.studio.scenery : placeOf, PlaceTables;
import engine.apps.studio.shapes : PieceDef;
import engine.apps.studio.world : Place, showCollision, skyOf;
import engine.apps.studio.workshop : Workshop;
import engine.assets.content : Content;
import engine.assets.files : FileSource;
import engine.client.builder.rows : BuildRows;
import engine.client.online : Online;
import engine.game.builtmap : BuiltMap;
import engine.game.collision : CollisionMap;
import engine.game.mapdata : buildCollision, MapTables, standingAt;
import engine.gpu.gpu : Gpu;
import engine.render.renderer : Renderer;
import engine.scene.frame : Frame;
import engine.server.arearows : AreaEntry, AreaTables;
import std.algorithm : countUntil, map;
import std.array : array;

final class Atlas
{
    private Gpu gpu;
    private Renderer renderer;
    private FileSource files;
    private const Content content;
    private const PieceDef[] pieces;
    private const string[] names;
    private const AreaTables rows;
    private CollisionMap[uint] solids;
    private BuiltMap[uint] built;   /// where players build. One is enough for each map: nobody is in two worlds at once
    private Workshop[uint] workshops;
    private Place[uint] places;
    private bool covered;           /// the screen is dark, and the next picture may take its time

    /// Pieces are what the things of every map are built from.
    this(Gpu gpu, Renderer renderer, FileSource files, const Content content, const PieceDef[] pieces)
    {
        this.pieces = pieces;
        this.gpu = gpu;
        this.renderer = renderer;
        this.files = files;
        this.content = content;
        names = content.namesIn("maps");
        rows = content.load!AreaTables;
    }

    /// The number of the map of this area.
    uint mapOf(string area) const { return rowOf(area).map.value; }

    private auto ref rowOf(string area) const { return rows.areas[content.namesIn("areas").countUntil(area)]; }

    /// The map of this area, for a fight without a server.
    Place fieldOf(string area)
    {
        const row = rowOf(area);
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

    /// With everything that players have built on it.
    const(CollisionMap) collisionOf(uint number)
    {
        const ground = groundOf(number);
        if (auto known = number in built)
            return known.map;
        const rows = at(number).load!BuildRows;
        if (!rows.colours.length)
            return ground;
        built[number] = new BuiltMap(ground, rows.world);
        return built[number].map;
    }

    private CollisionMap groundOf(uint number)
    {
        if (auto known = number in solids)
            return *known;
        return solids[number] = buildCollision(at(number).load!MapTables);
    }

    /// For whoever builds on this map, or null where nobody can.
    Workshop workshopAt(uint number)
    {
        if (auto known = number in workshops)
            return *known;
        collisionOf(number);
        return workshops[number] = number in built ? new Workshop(gpu, renderer, at(number), pieces, groundOf(number), built[number]) : null;
    }

    Place placeAt(uint number)
    {
        if (auto known = number in places)
            return *known;
        const scene = at(number).load!PlaceTables;
        auto place = scene.scenery.length || scene.things.length ? placeOf(renderer, files, collisionOf(number), scene, pieces)
            : showCollision(renderer, collisionOf(number));
        if (!scene.daylight.length)
            place.sky = skyOf(files);
        place.markers = at(number).load!MapTables.markers;
        return places[number] = place;
    }

    /// Where people log in, and how one sees it before that.
    Place entrance(out EntranceViewDef[] views)
    {
        foreach (ref row; rows.areas)
            foreach (ref kind; rows.kinds)
                if (kind.id == row.kind && kind.entry == AreaEntry.login)
                {
                    views = at(row.map.value).load!EntranceViews.entranceViews;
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
