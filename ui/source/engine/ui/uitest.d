/// Which widget takes a click, and how much of a bar shows.
module engine.ui.uitest;

version (unittest):

import engine.core.math : Vec2, Vec4;
import engine.ui.defs;
import engine.ui.ui : sample;

@safe unittest // The one on top takes the click, for its whole screen. Not what is hidden, also inside something hidden, nor what takes none.
{
    WidgetDef holder = {screen: "holder", name: "holder", size: Vec2(200, 100), point: Point.topLeft};
    WidgetDef root = {screen: "s", name: "root", size: Vec2(100, 100), point: Point.topLeft};
    WidgetDef part = {screen: "s", name: "part", kind: Kind.picture, size: Vec2(50, 50), point: Point.topLeft, clickable: true};
    WidgetDef cover = {screen: "cover", name: "cover", kind: Kind.picture, strata: Strata.tooltip, size: Vec2(200, 200), point: Point.topLeft};
    auto ui = sample([holder, root, part, cover]);
    const under = ui.create("s"), inside = ui.create("holder"), over = ui.create("s", inside);
    ui.create("cover");
    ui.draw();
    assert(ui.clickableAt([10, 10]) == over && !ui.clickableAt([60, 60]) && !ui.clickableAt([float.nan, 10]));
    ui.showOnly([under]);
    assert(ui.clickableAt([10, 10]) == under);
    ui.showOnly(null);
    assert(ui.clickableAt([10, 10]) == over);
    ui[inside].shown = false;
    assert(ui.clickableAt([10, 10]) == under);
    ui[under].shown = false;
    assert(!ui.clickableAt([10, 10]));
}

@safe unittest // a bar shows its share, also of its picture, and a copy lies in its parent
{
    WidgetDef holder = {screen: "holder", name: "holder", size: Vec2(200, 100), point: Point.bottomLeft};
    WidgetDef bar = {screen: "bar", name: "bar", kind: Kind.bar, size: Vec2(100, 10), point: Point.topLeft, part: Vec4(0, 0, 0.5, 1)};
    auto ui = sample([holder, bar]);
    const holds = ui.create("holder");
    const first = ui.create("bar", holds);
    ui[first].share = 0.25;
    ui[first].offset = Vec2(10, -20);
    const quads = ui.draw.quads;
    assert(quads.length == 1 && quads[0].place == Vec4(10, 688, 35, 698) && quads[0].part == Vec4(0, 0, 0.125, 1));
    ui[first].share = 0;
    assert(ui.draw.quads.length == 0);
}
