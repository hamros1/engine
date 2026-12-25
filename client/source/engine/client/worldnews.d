/// What the server says about a world that somebody has built. Handlers of ClientState, which mixes them in. They only keep the messages in their order, for whoever shows it.
module engine.client.worldnews;

import engine.protocol;
import std.sumtype : SumType;

alias WorldNews = SumType!(WorldBegins, WorldPieces, PiecesChanged, WorldRights, SetMood, BuildRefused, Blueprints);

package mixin template WorldHandlers()
{
    @Handles(State.inArea) void on(in WorldBegins m) { heard(m.tick); world.built ~= WorldNews(m); }
    @Handles(State.inArea) void on(in WorldPieces m) { world.built ~= WorldNews(WorldPieces(m.isLast, m.pieces.dup)); }
    @Handles(State.inArea) void on(in PiecesChanged m) { heard(m.tick); world.built ~= WorldNews(PiecesChanged(m.tick, m.by, m.request, m.pieces.dup, m.gone.dup)); }
    @Handles(State.inArea) void on(in WorldRights m) { world.built ~= WorldNews(WorldRights(m.yours, m.visitors, m.named.dup, m.guests.dup)); }
    @Handles(State.inArea) void on(in SetMood m) { world.built ~= WorldNews(m); }
    @Handles(State.inArea) void on(in BuildRefused m) { world.built ~= WorldNews(m); }
    @Handles(State.inArea) void on(in Blueprints m) { world.built ~= WorldNews(Blueprints(m.place, m.name, m.pieces.dup)); }
}
