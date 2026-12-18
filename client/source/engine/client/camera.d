/// The camera behind the player. It comes closer when something stands in between.
module engine.client.camera;

import engine.core.math : cross, Vec3;
import engine.game.collision : CollisionMap;
import engine.scene.frame : Camera;
import std.algorithm : max;

/// What the camera turns around is the head, which is this high above the feet.
enum float headHeight = 1.9f;

Camera behind(const CollisionMap map, Vec3 feet, float yaw, float pitch, float distance) pure nothrow @nogc @safe
{
    enum float margin = 0.3f;           // so that the near plane does not cut into the wall
    Camera camera = {yaw: yaw, pitch: pitch};
    const head = feet + Vec3(0, 0, headHeight);
    const back = camera.forward * -1;
    const right = camera.right * margin, up = cross(camera.right, camera.forward) * margin;
    bool seesHead(float off)
    {
        const there = head + back * off;
        return map.isClear(head, there) && map.isClear(head, there + right) && map.isClear(head, there - right)
            && map.isClear(head, there + up) && map.isClear(head, there - up);
    }
    float free = 0, blocked = distance + margin;
    if (seesHead(blocked))
        free = blocked;
    else
        foreach (i; 0 .. 12)
        {
            const middle = (free + blocked) / 2;
            if (seesHead(middle))
                free = middle;
            else
                blocked = middle;
        }
    camera.position = head + back * max(free - margin, 0);
    return camera;
}

unittest // free behind, and a wall three yards behind the player
{
    import engine.core.math : length;
    import engine.game.collision : Triangle;

    const feet = Vec3(0, 0, 0), head = Vec3(0, 0, headHeight);
    const open = new CollisionMap([], []);
    assert(length(behind(open, feet, 0, 0, 10).position - Vec3(-10, 0, headHeight)) < 1e-4);
    const wall = new CollisionMap([Triangle(Vec3(-3, -50, -50), Vec3(-3, 50, -50), Vec3(-3, 0, 90))], []);
    assert(length(behind(wall, feet, 0, 0, 10).position - Vec3(-2.7, 0, headHeight)) < 0.01);
    assert(length(behind(wall, feet, 0, 0, 2).position - Vec3(-2, 0, headHeight)) < 1e-4);
    assert(behind(wall, feet, 3.1416, 0, 10).position.x > 9.9);
}

unittest // a ledge just under the line from the head to the camera
{
    import engine.core.math : length;
    import engine.game.collision : Triangle;

    // three yards back, its edge 0.02 below the head: the middle line passes above it, but the picture would show it
    const ledge = new CollisionMap([Triangle(Vec3(-3, -50, headHeight - 0.02f), Vec3(-3, 50, headHeight - 0.02f), Vec3(-3, 0, -90))], []);
    assert(length(behind(ledge, Vec3(0, 0, 0), 0, 0, 10).position - Vec3(-2.7, 0, headHeight)) < 0.01);
}
