/// All keys and what the mouse does while one builds, one line for each.
module engine.client.builder.keylist;

import engine.client.builder.rows : BuildKeyDef;
import engine.core.math : Vec2;
import engine.ui.ui : Ui, WidgetId;

package WidgetId keyList(Ui ui, const BuildKeyDef[] rows, scope string delegate(const BuildKeyDef) keyName)
{
    const keys = ui.create("buildKeys");
    size_t line;
    foreach (i, ref row; rows)
    {
        if (!row.title.length)
            continue;
        const place = ui.create("buildKey", keys);
        ui[place].offset = ui[place].offset + Vec2(0, -float(line++) * ui[place].size.y);
        string all = keyName(row);
        foreach (ref more; rows[i + 1 .. $])
        {
            if (more.title.length)
                break;
            all ~= " " ~ keyName(more);
        }
        ui[ui.part(place, "key")].text = all;
        ui[ui.part(place, "title")].text = row.title;
    }
    ui[keys].size = Vec2(ui[keys].size.x, line * 15 + 50);
    return keys;
}
