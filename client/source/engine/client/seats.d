/// The way out of a match before its end, and back into it, by the menu. Whether one is sure the server asks, like everything else that is asked.
module engine.client.seats;

import engine.client.online : Online;
import engine.client.play : Play;
import engine.protocol.errands : LeaveArea;
import engine.protocol.seats : SeatState, TakeSeat;

/// Offers what the server allows now, and sends what the player has chosen.
package void followSeat(Online online, Play play)
{
    auto menu = play.presentation.hud.menu;
    const seat = online.client.together.seat;
    menu.mayLeaveMatch = seat.state == SeatState.mayLeave;
    menu.mayRejoin = seat.state == SeatState.kept;
    if (menu.leavesMatch && menu.mayLeaveMatch)
        online.send(LeaveArea(seat.matchId));
    if (menu.rejoins && menu.mayRejoin)
        online.send(TakeSeat(seat.matchId));
    menu.leavesMatch = menu.rejoins = false;
}
