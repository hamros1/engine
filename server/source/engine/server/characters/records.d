/// What is kept of players, and how it is asked for. Nothing here waits, and no answer comes in the step of its question.
module engine.server.characters.records;

import engine.game.defs : ClassId;
import engine.game.world : Verdict;
import engine.server.arearows : AreaEntry;

struct Character
{
    string name;
    ClassId class_;
    ubyte level;                    /// not kept: everybody has the highest
    ulong number;                   /// 0 for a computer's
}

/// Names one area for ever: areas are counted from 1 again at each start of the server, runs are not.
struct RunArea
{
    uint run, area;
}

/// How an area ended, told once. Not what anybody gets for it.
struct AreaEnd
{
    /// Somebody with an account who took part, also if their connection was lost at the end.
    struct Part
    {
        ulong account;
        ubyte side;
    }

    RunArea area;
    AreaEntry entry;                /// how one came in
    ubyte winner;                   /// a side, or 255 for none or several
    const(Verdict)[] verdicts;      /// by side, where goals decide
    const(Part)[] parts;            /// in the order of their units
}

/// A question, or a change and a question in one.
struct Request
{
    enum Kind
    {
        run,                        /// the server starts: a number that no other start has
        account,                    /// the number of a name. A new name gets a new one
        character,                  /// somebody comes, to play this class
    }

    Kind kind;
    ulong number;                   /// the answer has the same
    string name;
    ulong account;
    ClassId class_;
}

struct Answer
{
    Request request;
    uint run;
    ulong account;
    Character character;
}

/// Answers come in the order of the requests, each once. Whoever asks takes them once in every step, until there are none left. What was asked
/// after that began is answered the next time at the earliest, also from memory, or somebody would come to rely on an answer at once.
interface Records
{
    void ask(const Request request);
    bool next(out Answer answer);
}
