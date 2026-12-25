/// Who is whose friend, as worlds ask it.
module engine.server.worldfriends;

import engine.protocol : RelationKind;
import engine.server.characters : Characters, Known;
import std.uni : toLower;

/// The friend of this account with this number, or nobody. Of somebody who is not here nothing is known.
package Known friendOf(const Characters characters, ulong account, ulong other)
{
    const one = other in characters.known(account);
    return one && one.tie.kind == RelationKind.friend ? *one : Known.init;
}

package ulong friendNamed(const Characters characters, ulong account, string name)
{
    foreach (other, ref one; characters.known(account))
        if (one.tie.kind == RelationKind.friend && isSameName(one.name, name))
            return other;
    return 0;
}

/// As everywhere: names that differ only in small and capital letters are the same.
package bool isSameName(string one, string other)
{
    return one.toLower == other.toLower;
}
