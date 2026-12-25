/// The three strikes: whoever forges by hand hits the glowing piece with the mouse. It cannot fail, and whoever does nothing sees them fall by themselves.
/// The server has made the piece already. How it looks is in scene.d. Every number is ours.
module engine.client.forge.strikes;

import engine.core.input : InputEvent, Key, MouseButton;
import std.algorithm : max, min;

package(engine.client) struct Strikes
{
    enum ubyte most = 3;
    enum float patience = 3.2f, falls = 0.3f, rests = 1.5f;     /// seconds: until a strike falls by itself, how long it takes, and how long the finished piece is seen

    ubyte landed;
    bool flashes;                           /// the last one is an impact frame. Whoever draws it has asked whether it may be
    private bool on, down, known;           /// it goes on, the hammer is on its way down, and the last one was asked about
    private float since = 0;                /// that this began

    bool isOn() const { return on; }

    /// Nothing more is to be hit.
    bool isDone() const { return on && landed == most; }

    void begin()
    {
        this = Strikes.init;
        on = true;
    }

    void skip()
    {
        on = false;
    }

    /// The mouse. While the hammer falls it does nothing.
    void hit()
    {
        if (on && !down && landed < most)
        {
            down = true;
            since = 0;
        }
    }

    /// Whether a strike has landed now: then it is heard, and in the same picture it is seen.
    bool step(float seconds)
    {
        if (!on)
            return false;
        since += seconds;
        if (down && since >= falls)
        {
            down = false;
            landed++;
            since = 0;
            return true;
        }
        if (landed == most && since >= rests)
            on = false;
        else if (!down && landed < most && since >= patience)
            hit();
        return false;
    }

    /// The left button hits and Escape ends it. Any other key or button ends it too, and does what it always does: so whoever walks away sees the world.
    bool takes(const InputEvent event)
    {
        if (!on || event.kind != InputEvent.Kind.keyDown && event.kind != InputEvent.Kind.buttonDown)
            return false;
        if (event.kind == InputEvent.Kind.buttonDown && event.button == MouseButton.left)
        {
            hit();
            return true;
        }
        skip();
        return event.kind == InputEvent.Kind.keyDown && event.key == Key.escape;
    }

    // ---- what is seen

    /// Once after the last one: is it new?
    bool isNews()
    {
        const news = isDone && !known;
        known = known || news;
        return news;
    }

    /// How high the hammer is: 0 when it hits, 1 while it waits. Before it falls it is drawn back further, and afterwards it goes up again slowly.
    float raised() const
    {
        enum float turns = 0.4f, highest = 1.7f;        // the share of its way after which it falls, and how high it is then
        if (!down)
            return landed ? min(1.0f, since / 0.5f) : 1;
        const gone = min(1.0f, since / falls);
        if (gone < turns)
            return 1 + (highest - 1) * gone / turns;
        const share = (gone - turns) / (1 - turns);
        return highest * (1 - share * share);
    }

    /// 1 when one has just landed, 0 after a third of a second.
    float flash() const { return landed && !down ? max(0.0f, 1 - since / 0.35f) : 0; }

    /// How much of its shape the piece has, 0 to 1. It jumps with each strike and swings into place.
    float grown() const
    {
        const share = (landed - 0.35f * flash * flash) / most;
        return max(0.0f, share);
    }

    /// 1 when it comes from the fire, 0 when it is black.
    float heat() const { return isDone ? max(0.0f, 0.5f - since / 0.9f) : 1 - landed / float(most) * 0.75f + 0.2f * flash; }

    float age() const { return since; }
}

unittest // Nobody does anything: three times 3.2 and 0.3 seconds, and 1.5 at the end, are the 12 that the page allows. Whoever hits at once needs 3 * 0.3 + 1.5
{
    import std.math : isClose;

    static float lasts(bool hits)
    {
        Strikes one;
        one.begin();
        float all = 0;
        for (; one.isOn; all += 0.05f)
        {
            if (hits)
                one.hit();
            one.step(0.05f);
        }
        return all;
    }
    assert(isClose(lasts(false), 12, 0.03) && isClose(lasts(true), 2.4, 0.09));
}

unittest // The left button hits, and not again while the hammer falls. Escape ends it and nothing else hears of it. A step forwards ends it and is still a step
{
    Strikes one;
    const click = InputEvent(kind: InputEvent.Kind.buttonDown, button: MouseButton.left), escape = InputEvent(kind: InputEvent.Kind.keyDown, key: Key.escape), forwards = InputEvent(kind: InputEvent.Kind.keyDown, key: Key.w);
    assert(!one.takes(click));
    one.begin();
    assert(one.raised == 1 && one.takes(click) && one.grown == 0);
    assert(!one.step(0.1f) && one.takes(click) && one.raised > 1.5f);       // the hammer is still falling
    assert(one.step(0.21f) && one.landed == 1 && one.isOn && one.flash == 1);
    one.step(0.4f);
    assert(one.flash == 0 && one.grown > 0.33f && one.grown < 0.34f && !one.isNews);
    assert(one.takes(escape) && !one.isOn && !one.takes(escape));
    one.begin();
    assert(!one.takes(forwards) && !one.isOn);
}
