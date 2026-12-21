/// Real animation rows at the boundary between the last grounded sample and takeoff.
module engine.apps.studio.test.stride;

import engine.apps.studio.test.repeated : Bodies;
import engine.client.view.animator : Showing;
import engine.client.view.stage : Look, Stage;
import engine.client.view.track : Pose, Track;
import engine.core.math : Vec3;
import engine.core.time : Tick;
import engine.game.unit : Body, Medium, UnitId;
import std.math : abs;

private enum runner = UnitId(1);

/// One tick spans 12 of these test clock units. Present after each complete input
/// interval, never rounding up to the next tick to reach a marker.
private void run(const Look look, int start, int jump, int[] crossings, int[] cadence)
{
    auto stage = new Stage(null, null);
    stage.add(look, 0);
    Showing[1] units;
    int tick, previous, time;
    size_t contacts;
    Body body;
    for (size_t i; tick < jump + 10; i++)
    {
        const elapsed = cadence[i % cadence.length];
        time += elapsed;
        while (tick < time / 12)
        {
            tick++;
            const before = body;
            if (tick >= start)
                body.velocity.x = 7;
            if (tick == jump)
            {
                body.medium = Medium.air;
                body.velocity.z = 7.9555f;
            }
            body.position += body.velocity / 60;
            stage.travel(runner).grounded(before, body);
        }
        units[0].medium = body.medium;
        units[0].velocity = body.velocity;
        stage.advance(units, runner, elapsed / 720.0f);
        foreach (step; stage.steps)
        {
            assert(step == runner && contacts < crossings.length);
            const crossing = crossings[contacts++];
            assert(previous < crossing && crossing <= tick);
        }
        stage.steps = null;
        assert(contacts == crossings.length || crossings[contacts] > tick);
        previous = tick;
    }
    assert(contacts == crossings.length);
}

unittest
{
    auto bodies = Bodies.load();
    auto look = bodies.sides[0].fighter.look;
    foreach (cadence; [[24], [12], [5], [7, 17, 6, 30]])
    {
        // At 7 yd/s and 6.45 clip speed, step 4 passes 67 ms, step 30
        // passes 533. Step 107 passes 2 * 933 + 67 = 1933 ms.
        run(look, 52, 55, [], cadence);
        run(look, 52, 56, [55], cadence);
        run(look, 52, 57, [55], cadence);
        run(look, 52, 82, [55, 81], cadence);
        run(look, 51, 158, [54, 80, 106, 132, 157], cadence);
    }
}
