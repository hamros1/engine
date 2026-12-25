/// The world of one's own on the player's side: what the server tells of it goes to the tool, and what the tool wishes goes to the server.
module engine.client.worlds;

import engine.client.builder.served : ServedSite;
import engine.client.online : Online;
import engine.client.play : Play;
import engine.protocol.errands : LeaveArea;
import engine.protocol.worlds : WorldBegins;
import std.sumtype : match;

final class Worlds
{
    private Online online;
    ServedSite site;
    private uint area;                      /// the number of the area that is such a world
    private uint seen;                      /// and of the one where they were last

    this(Online online)
    {
        this.online = online;
        site = new ServedSite((wish) { wish.match!((ref const message) => online.send(message)); });
    }

    /// Whether the player is in one.
    bool isThere() const { return area && area == online.client.world.area.matchId; }

    /// It is their own and nothing has been built there: they are told how one begins.
    bool isBare() const { return isThere && site.owns && !site.world.count && !site.pieces.length; }

    /// Everything that has come since the last picture.
    void follow(Play play)
    {
        auto world = &online.client.world;
        foreach (ref one; world.built)
        {
            site.hear(one);
            one.match!((ref const WorldBegins _) { area = world.area.matchId; }, (ref const _) {});     // a refusal is heard anywhere
        }
        world.built = null;
        if (seen != world.area.matchId)
            play.presentation.hud.windows.small.arrive();
        seen = world.area.matchId;
        auto menu = play.presentation.hud.menu;
        menu.mayEnterWorld = !isThere && online.social.maySeek && !online.errand.isAway;
        if (!isThere)
        {
            menu.goesHome = false;
            site.leave();
            return;
        }
        menu.mayGoHome = true;
        if (menu.goesHome)
            online.send(LeaveArea(area));
        menu.goesHome = false;
    }
}
