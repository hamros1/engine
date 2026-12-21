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
                body.velocity.x = 8.5;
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
        // At 8.5 yd/s and 9.74 clip speed a step is 14.545 ms: step 5 passes 67 ms, step 28
        // passes 400. Step 97 passes 2 * 667 + 67 = 1401 ms.
        run(look, 52, 56, [], cadence);
        run(look, 52, 57, [56], cadence);
        run(look, 52, 58, [56], cadence);
        run(look, 52, 80, [56, 79], cadence);
        run(look, 51, 148, [55, 78, 101, 124, 147], cadence);
    }
}
