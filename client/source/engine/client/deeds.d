/// What the server has said about deeds, as it was last told. To this player alone, wherever they are.
module engine.client.deeds;

import engine.protocol : FirstName, FirstRow, FirstWins, FormsKnown, FormWon, TitleRow;

struct DeedNews
{
    FormsKnown own;
    FirstWins everybodys;
    FormWon[] won;                      /// since somebody last looked, the oldest first
}

package FormsKnown copyOf(const FormsKnown told)
{
    TitleRow[] titles;
    foreach (ref row; told.titles)
        titles ~= TitleRow(row.title, row.mission, row.form, row.friends, row.vows.dup);
    return FormsKnown(told.all.dup, titles, told.owned.dup);
}

/// The words of a message lie in its packet, so they are copied.
package FirstWins copyOf(const FirstWins told)
{
    FirstRow[] all;
    foreach (ref row; told.all)
    {
        FirstName[] names;
        foreach (ref one; row.names)
            names ~= FirstName(one.name.idup);
        all ~= FirstRow(row.mission, row.form, names, row.fastest.idup, row.fastestMs);
    }
    return FirstWins(all, told.shares.dup);
}
