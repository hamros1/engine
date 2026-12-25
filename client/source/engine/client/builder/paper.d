/// What the windows of the tool are drawn on: dark strips cut by hand, with a torn head in red, as the fight interface is. All ours.
module engine.client.builder.paper;

import engine.client.ink;
import engine.core.math : Vec2, Vec4;
import engine.scene.flat : FlatVertex;

package enum Vec4 red = Vec4(0.72f, 0.09f, 0.09f, 1);

/// Under a window or a row of buttons. One is the pixels of a unit.
package void sheet(ref FlatVertex[] paint, Vec4 box, float one, uint seed, Vec4 ground)
{
    const strip = Strip(box, box.w - box.y < 60 * one ? 8 * one : 0, 2.5f * one, seed);
    strip.draw(paint, black, 0, 1, 3.5f * one);
    strip.draw(paint, ground);
}

package void head(ref FlatVertex[] paint, Vec4 box, float one, uint seed, const(char)[] title)
{
    const strip = Strip(Vec4(box.x - 6 * one, box.y - 5 * one, box.x + (46 + title.length * 9.5f) * one, box.y + 24 * one), 9 * one, 1.5f * one, seed + 40);
    strip.draw(paint, black, 0, 1, 3 * one);
    strip.draw(paint, red);
    strip.tear(paint, red, 1, 9 * one);
    write(paint, title, Vec2(box.x + 9 * one, box.y + 10 * one), 15 * one, -1, paper, seed);
}

/// One line of advice on paper, or in red what did not work.
package void line(ref FlatVertex[] paint, Vec4 box, float one, bool refuses)
{
    const strip = Strip(box, 9 * one, 2 * one, 77), ground = refuses ? red : paper;
    strip.draw(paint, black, 0, 1, 3.5f * one);
    strip.draw(paint, ground);
    strip.tear(paint, ground, 1, 9 * one);
}
