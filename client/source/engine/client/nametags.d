/// Names over the heads of whoever stands about where nobody fights, in our own letters: red paper for the people who live there, and under the name of a
/// player what they have earned, in plain letters or in strokes of gold. Sizes are ours.
module engine.client.nametags;

import engine.client.ink;
import engine.core.math : Mat4, Vec2, Vec3, Vec4;
import engine.client.titles : drawTitle;
import engine.scene.flat : FlatVertex, Quad;
import engine.uimodel.views : NameMark, NameView;
import std.algorithm : clamp, sort;
import std.math : sin;

/// The nearest lies on top. NameOf gives the point over a unit's head where its name belongs.
void drawNames(ref FlatVertex[] paint, ref Quad[] pictures, const NameView[] names, const Mat4 projection, Vec2 window, scope Vec3 delegate(uint unit) nameOf, float clock = 0)
{
    static struct Place
    {
        const(NameView)* view;
        Vec2 at;
        float depth;
    }
    enum Vec4 red = Vec4(0.72f, 0.09f, 0.09f, 1), pale = Vec4(0.80f, 0.74f, 0.66f, 1);
    Place[] places;
    foreach (ref view; names)
    {
        const at = nameOf(view.unit), seen = projection * Vec4(at.x, at.y, at.z + 0.35f, 1);
        if (seen.w > 0.2f)
            places ~= Place(&view, Vec2((seen.x / seen.w + 1) / 2 * window.x, (1 - seen.y / seen.w) / 2 * window.y), seen.w);
    }
    places.sort!((a, b) => a.depth > b.depth);
    foreach (ref place; places)
    {
        const height = window.y * 0.019f * clamp(11 / place.depth, 0.6f, 1.1f);     // full size up to 10 yards away
        if (place.view.person)
        {
            const half = (place.view.name.length * 0.36f + 0.55f) * height;
            const middle = place.at.y - (place.view.title.length ? height * 1.1f : 0);
            const strip = Strip(Vec4(place.at.x - half, middle - height * 0.8f, place.at.x + half, middle + height * 0.8f), height * 0.5f, 1, place.view.unit);
            strip.draw(paint, black, 0, 1, height * 0.14f);
            strip.draw(paint, red);
        }
        const title = place.view.title.length > 0;      // the name makes room for it, and it stays off the head
        const over = title ? height * 1.1f : 0;
        if (place.view.mark == NameMark.goal)
            glint(paint, place.at - Vec2(0, over + height * 3.4f), height * 2.1f * (1 + 0.22f * sin(clock * 5)));
        else if (place.view.mark)
            sign(paint, place.at - Vec2(0, over + height * 2.9f), height * 1.5f, place.view.mark == NameMark.first ? red : pale);
        write(paint, place.view.name, place.at - Vec2(0, over), height, 0, paper, place.view.unit * 7);
        if (title)
            drawTitle(paint, pictures, place.view.title, place.view.golden, place.view.sign, place.at + Vec2(0, height * 0.12f), height * (place.view.golden ? 0.92f : 0.80f), place.view.unit * 11);
    }
}

/// A star with four long points that swells and shrinks: here is what has to be used.
private void glint(ref FlatVertex[] paint, Vec2 middle, float size)
{
    enum Vec4 gold = Vec4(1, 0.80f, 0.32f, 1);
    foreach (rim; [0.30f * size, 0])
        foreach (turned; [false, true])
        {
            const far = size * (turned ? 0.72f : 1) + rim * 1.6f, wide = 0.22f * size + rim * 0.6f;
            const along = turned ? Vec2(far, 0) : Vec2(0, far), across = turned ? Vec2(0, wide) : Vec2(wide, 0);
            triangle(paint, middle + along, middle + across, middle - across, rim ? black : gold);
            triangle(paint, middle - along, middle + across, middle - across, rim ? black : gold);
        }
}

/// Two strokes of a brush, a long one and a dot: they have something for you.
private void sign(ref FlatVertex[] paint, Vec2 middle, float size, Vec4 colour)
{
    foreach (rim; [0.22f * size, 0])        // black around it, so that it stands before anything
    {
        const ink = rim ? black : colour;
        stroke(paint, middle + Vec2(0.10f * size, -size - rim), middle + Vec2(-0.02f * size, 0.42f * size + rim), 0.44f * size + rim, ink);
        star(paint, middle + Vec2(-0.04f * size, 0.92f * size), Vec2(0.30f * size + rim / 2, 0.30f * size + rim / 2), 9, 5, ink);
    }
}

unittest // who is behind the camera has no name on the screen, and in front it stays near the head
{
    import engine.scene.frame : Camera;
    import std.math : abs;

    const projection = Camera(Vec3(0, 0, 0)).projection(16 / 9.0f);
    const names = [NameView(1, "Akari", true), NameView(2, "Erna")];
    FlatVertex[] behind, ahead;
    Quad[] none;
    drawNames(behind, none, names, projection, Vec2(1600, 900), unit => Vec3(-10, 0, 0));
    drawNames(ahead, none, names, projection, Vec2(1600, 900), unit => Vec3(10, 0, -0.35f));
    assert(!behind.length && ahead.length);
    foreach (ref corner; ahead)
        assert(abs(corner.place.x - 800) < 60 && abs(corner.place.y - 450) < 20);
}

unittest // a title keeps off the head: at 10 yards a line is 900 * 0.019 * 1.1 = 18.8 pixels high, and no part of a title is a whole line under the place of the name
{
    import engine.scene.frame : Camera;

    float lowest(NameView view)
    {
        FlatVertex[] all;
        Quad[] none;
        drawNames(all, none, [view], Camera(Vec3(0, 0, 0)).projection(16 / 9.0f), Vec2(1600, 900), unit => Vec3(10, 0, -0.35f));
        float low = 0;
        foreach (ref corner; all)
            low = corner.place.y > low ? corner.place.y : low;
        return low;
    }
    NameView plain = {unit: 1, name: "AKARI", title: "AKARI"}, golden = {unit: 1, name: "AKARI", title: "AKARI", golden: true};
    assert(lowest(plain) < 450 + 18.8f && lowest(golden) < 450 + 18.8f * 1.2f && lowest(golden) > lowest(plain));
}
