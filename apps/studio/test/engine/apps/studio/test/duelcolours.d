/// The cloth of a duel's flag has the colours of the two classes by which one knows them everywhere, on the real rows.
module engine.apps.studio.test.duelcolours;

import engine.apps.studio.screen : looksOf;
import engine.apps.studio.tables : LookTables;
import engine.assets.content : Content;
import engine.client.view.duelflags : colourOf;
import std.math : round;

unittest // living weapon pink, machine body yellow, curse user violet, psychic light blue. A class without one has gold
{
    const looks = looksOf(Content.named("../..", "free").load!LookTables);
    static immutable uint[13] colours = [3: 0xFF4F87, 4: 0xFF4F87, 5: 0xF2E52E, 6: 0xFF4F87, 7: 0xF2E52E, 8: 0xA24BFF, 9: 0xA24BFF, 10: 0x1FD3EE, 11: 0xA24BFF, 12: 0x1FD3EE];
    uint seen(uint class_)
    {
        const colour = colourOf(looks, class_);
        return cast(uint) round(colour.x * 255) << 16 | cast(uint) round(colour.y * 255) << 8 | cast(uint) round(colour.z * 255);
    }
    foreach (class_; 3 .. 13)
        assert(seen(class_) == colours[class_]);
    assert(seen(99) == 0xDBAD3D);                       // 0.86, 0.68, 0.24
}
