/// What the screens are told of missions, once a frame: the sheet at a gate, and what is to be done.
module engine.uimodel.errands;

struct GoalLine
{
    string text;
    bool done;
    bool holds;                     /// for the whole mission: it is never struck out, and stands below the others in a quieter colour
}

/// What is to be done here. Without a title there is no mission.
struct GoalsView
{
    string title, rank;
    GoalLine[] lines;
    uint stage;                     /// with the next one, everything of the one before is done
    bool isBare;                    /// instead of a mission: a world of one's own where nothing stands yet
}

/// How a place is drawn on the sheet of paper.
enum PaperMark : ubyte { village, mission, wanted }

/// Whether one can go to a place, and why not. Here: it is where they stand.
enum PaperWay : ubyte { here, open, notTaken, tooMany, notLeader }

/// A form of whoever waits at a place, as a seal of wax under its mark. Ours.
struct SealView
{
    ubyte form;
    bool open, won;
    string says;                    /// what it is, or what opens it
}

struct PaperPlace
{
    string title, road;
    float[2] at;
    PaperMark mark;
    PaperWay way;
    uint mission;
    string asks;                    /// the name of whoever asks people to go there
    SealView[] seals;               /// none, if there is only one form
}

/// The sheet with the places to which a gate leads. Without places nobody stands at one.
struct PaperView
{
    PaperPlace[] places;
    uint told;                      /// another number each time that the server says it

    PaperView copy() const
    {
        PaperPlace[] all;
        foreach (ref place; places)
            all ~= PaperPlace(place.tupleof[0 .. $ - 1], place.seals.dup);
        return PaperView(all, told);
    }
}
