/// Records on a line that breaks, as a seed says. What the store does with a real database has to come to the same.
module engine.server.test.bad;

import engine.core.random : Random;
import engine.server.characters;

/// Records of a test, which wants to know what was asked and whether anything is on its way.
abstract class Watched : Records
{
    const(Request)[] asked;         /// all of them, each once

    size_t waiting() const;
}

/// Does one request after the other, as a store with one connection does. Of a hundred, 7 are lost before they are saved, and 7 are saved and only the answer
/// is lost. Then the line is gone for up to two seconds, and the request is made again. One in a hundred finds nobody there for a minute.
/// A third of the answers takes up to half a second, and one in ten comes again within ten seconds.
final class Bad : Watched
{
    private static struct Second
    {
        Answer answer;
        ulong due;
    }

    private Records behind;
    private Random random;
    private const(Request)[] held;  /// without an answer, in their order
    private Answer[] ready;
    private Second[] again;
    private ulong now, busyUntil;
    private bool begun, underWay, losesAnswer;
    size_t[4] did;                  /// how often a change was lost, an answer was, nobody was there, an answer came twice

    this(Records behind, ulong seed)
    {
        this.behind = behind;
        random = Random(seed);
    }

    override size_t waiting() const
    {
        return held.length;
    }

    void ask(const Request request)
    {
        asked ~= request;
        held ~= request;
    }

    bool next(out Answer answer)
    {
        if (!begun)
        {
            begun = true;
            work();
        }
        if (ready.length)
        {
            answer = ready[0];
            ready = ready[1 .. $];
            return true;
        }
        foreach (i, ref one; again)
            if (one.due <= now)
            {
                answer = one.answer;
                again = again[0 .. i] ~ again[i + 1 .. $];
                return true;
            }
        now++;
        begun = false;
        return false;
    }

    private void work()
    {
        if (now < busyUntil)
            return;
        if (underWay)
        {
            underWay = false;
            Answer one, answer;
            while (behind.next(one))
                answer = one;
            if (losesAnswer)
            {
                did[1]++;
                busyUntil = now + 1 + random.below(120);
                return;
            }
            ready ~= answer;
            held = held[1 .. $];
            if (random.below(10) == 0)
            {
                did[3]++;
                again ~= Second(answer, now + 1 + random.below(600));
            }
        }
        if (!held.length)
            return;
        const luck = random.below(100);
        if (luck == 0)
        {
            did[2]++;
            busyUntil = now + 3600;
        }
        else if (luck < 8)
        {
            did[0]++;
            busyUntil = now + 1 + random.below(120);
        }
        else
        {
            behind.ask(held[0]);
            underWay = true;
            losesAnswer = luck < 15;
            busyUntil = now + 1 + (random.below(3) ? 0 : random.below(30));
        }
    }
}
