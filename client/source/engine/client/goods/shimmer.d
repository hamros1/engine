/// The light on a line that a thing has of its own: which line is shown, and where its one light stands. Only this may go on moving in a tooltip.
module engine.client.goods.shimmer;

import engine.core.math : Vec4;
import engine.scene.font : Shine;
import engine.uimodel.goods : ShineView;
import std.algorithm : clamp, min;
import std.math : cos, fmod, PI;

package struct Lit
{
    size_t line;
    Vec4 colour;
    Shine shine;
}

/// So many milliseconds after the tooltip opened.
package Lit litAt(const ShineView style, size_t lines, double ms) nothrow @nogc @safe
{
    enum double fade = 250;                         // ours: a line comes and goes so fast
    Lit lit = {colour: style.colour};
    double here = ms, share = 1;
    if (lines > 1 && style.turn)
    {
        lit.line = cast(size_t)(ms / style.turn) % lines;
        here = fmod(ms, style.turn);
        share = min(ms < style.turn ? 1 : here / fade, (style.turn - here) / fade);      // the first line is there at once
    }
    const round = style.pass + style.rest;
    if (round && !(style.once && ms >= style.pass))
    {
        const at = fmod(here, round) / style.pass;
        if (style.pulse)
            lit.colour = style.colour + (style.light - style.colour) * (at < 1 ? (1 - cos(cast(float) at * 2 * float(PI))) / 2 : 0);
        else if (at < 1)
            lit.shine = Shine(style.light, cast(float) at, style.width);
    }
    lit.colour.w *= clamp(cast(float) share, 0, 1);
    lit.shine.light.w = lit.colour.w;
    return lit;
}

unittest // A light that takes 2 s and rests for 1 s, on lines that change every 6 s
{
    const ShineView style = {colour: Vec4(0, 0, 0, 1), light: Vec4(1, 1, 1, 1), pass: 2000, rest: 1000, width: 6, turn: 6000};
    assert(litAt(style, 3, 0).line == 0 && litAt(style, 3, 0).colour.w == 1 && litAt(style, 3, 1000).shine.at == 0.5f);
    assert(litAt(style, 3, 2500).shine.width == 0 && litAt(style, 3, 3500).shine.at == 0.25f);
    assert(litAt(style, 3, 7000).line == 1 && litAt(style, 3, 13_000).line == 2 && litAt(style, 3, 18_500).line == 0);
    assert(litAt(style, 3, 6125).colour.w == 0.5f && litAt(style, 3, 5875).colour.w == 0.5f);
    assert(litAt(style, 1, 6125).colour.w == 1 && litAt(style, 1, 7000).shine.at == 0.5f);       // one line stays
}

unittest // a swell is brightest in its middle, and what passes once does not come back
{
    import std.math : abs;

    const ShineView slow = {colour: Vec4(0.2f, 0, 0, 1), light: Vec4(1, 0, 0, 1), pass: 4000, pulse: true, width: 1};
    assert(abs(litAt(slow, 1, 2000).colour.x - 1) < 1e-5f && abs(litAt(slow, 1, 1000).colour.x - 0.6f) < 1e-5f && litAt(slow, 1, 4000).colour.x == 0.2f);
    assert(litAt(slow, 1, 2000).shine.width == 0);
    const ShineView brush = {colour: Vec4(0, 0, 0, 1), light: Vec4(1, 1, 1, 1), pass: 1000, rest: 500, width: 6, once: true};
    assert(litAt(brush, 1, 500).shine.at == 0.5f && litAt(brush, 1, 2000).shine.width == 0);
}
