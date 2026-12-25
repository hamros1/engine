/// A jump that the server hears late, over the whole way through gate and match.
module engine.apps.rehearse.test.late;

import engine.apps.rehearse.test.world : Fight;
import engine.core.flags : Flags;
import engine.game.control : Button;
import engine.game.unit : Medium;
import engine.protocol.messages : MoveInput;
import std.math : abs, PI;

unittest // A jump on input 4 comes three steps late. It leaves the way its press pointed, not where the keys and the eyes of input 7 point.
{
    foreach (backs; [false, true])
    {
        auto fight = new Fight;
        fight.run(2);
        auto p = fight.players[0];
        auto own = p.client.world.own;
        auto way = Flags!Button(backs ? Button.back : Button.forward);
        foreach (_; 0 .. 3)
        {
            p.send(p.client.move(way, 0));
            fight.run();
        }
        auto pressed = way;
        pressed.add(Button.jump);
        MoveInput[] held;
        void press(Flags!Button buttons, float facing)
        {
            auto message = p.client.move(buttons, facing);
            message.inputs = message.inputs.dup;        // the client writes the next one into the same place
            held ~= message;
        }
        press(pressed, 0);
        fight.run(1);
        foreach (_; 0 .. 2)
        {
            press(Flags!Button(Button.left), PI / 2);
            fight.run(1);
        }
        press(Flags!Button(Button.left), PI / 2);
        foreach (ref message; held)
            p.send(message);
        fight.run();
        const body_ = fight.matches.stateOf(p.session).units[0].body_;
        // movement.txt: 7 forwards and 4.5 backwards. One step of the jump: 7.9555 - 19.2911 / 60.
        assert(body_.medium == Medium.air && abs(body_.velocity.z - 7.633982f) < 0.00001f);
        assert(abs(body_.velocity.x - (backs ? -4.5f : 7)) < 0.00001f && abs(body_.velocity.y) < 0.00001f);
        assert(abs(body_.facing - PI / 2) < 0.001f);        // the eyes are where they are now
        fight.run();
        assert(own.state.body_.velocity.x == body_.velocity.x && own.state.lastInput == 7);
    }
}
