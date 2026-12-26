# Audit 10: the interface toolkit and its screens

What it answers: how WoW 3.3.5a's interface is built (widgets, layout, drawing, input, text, templates, scripts, settings), how much of it is really used, and what our toolkit takes from it.
**Used today:** `ui` has WoW's strata, levels, layers, nine anchor points, two-anchor stretch and 768 unit scale, with screens as rows in `data/ui`. **Not built:** mouse input, focus, text input, templates, scripts, key bindings, settings (section 18).
What the interface *shows* (targeting, bars, frames, macros, tooltips) is in [audit 6](audit-6-social.md) part C. The next work is in [audit 28](audit-28-ui-and-social-hub.md).

**Sources.** `WE:` is `Engine/Source/` and `WC:` is `WoW/Source/` in the client decompilation, which says 90% of its functions are ported and may contain errors.
`FX:` is `Interface/FrameXML/`, `AO:` is `Interface/AddOns/`, `GX:` is `Interface/GlueXML/`, read from the developer's 3.3.5a client. That client is a repack: its custom patch Z was left out, but another change by the packer would not be noticed.
Counts are from our own scripts over those files and are text searches unless stated. **[guess]** marks a conclusion without a source.

**The main finding.** WoW's toolkit is small: 13 general widget types and about 560 methods. Its screens are large: about 229,000 lines that call 1,739 engine functions. So copy the toolkit, not the screens.

# Part A. How WoW does it
## 1. Widget types

```
ScriptObject ─ ScriptRegion (has a layout rectangle)
  ├ Region: Texture, FontString            (drawn, no input)
  └ Frame                                  (holds regions and child frames, gets input)
      ├ Button ─ CheckButton
      ├ StatusBar, Slider, ScrollFrame, EditBox, MessageFrame, ColorSelect, MovieFrame
      ├ (frame with links) ScrollingMessageFrame, SimpleHTML
      └ Model
ScriptObject ─ AnimationGroup, Animation (Alpha, Translation, Scale, Rotation, Path), ControlPoint
```

- The 13 general types are registered by name in one table (WE:FrameXML/FrameXML.cpp:407-423). The game adds its own on top: cooldown, tooltip, minimap, world view, quest area,
  and character, dress-up and tabard models (`WC:Ui/CGCooldown.h:19`, `WC:UIUtil/Tooltip.h:103`, `WC:Ui/MinimapFrame.h:136`, `WC:Ui/WorldFrame.h:106`, `WC:Ui/CharacterModelBase.h:16`).
- The game world itself is a frame, at the bottom. Nameplates and chat bubbles are frames made by C++ (`WC:Ui/NamePlateFrame.h:19`, `WC:Ui/ChatBubbleFrame.h:17`).
- A font is an object too: many strings share one, and a change to it reaches all of them (WE:Frame/CSimpleFont.h:22).

## 2. Anchors and layout

- **Nine points:** four corners, four edge middles, centre (WE:Frame/Types.h:12-23). An anchor is: my point, another region, its point, and an offset. The default other region is the parent.
- **Solving.** Each edge is found alone: an anchor on that side wins; otherwise the opposite edge plus the size; otherwise the centre and half the size
  (WE:Frame/CLayoutFrame.cpp:38-74, 266-287). So two opposite anchors stretch a region and its size is ignored.
- **Loops** are caught by a flag for each edge while it is being computed; the edge is then "undefined" (266-272).
- **Dirty handling.** A change puts the region in a waiting list, placed before the regions that depend on it (522-547). The list is solved at the start of the frame and again after the
  scripts ran (WE:Frame/CSimpleTop.cpp:867-891). If a rectangle changes, those anchored to it are queued. Hidden frames wait until shown (WE:Frame/CSimpleFrame.cpp:1868, 1902).
- **Asking for a size** solves that region at once, so scripts may measure text and then place things by it (CLayoutFrame.cpp:795-812).
- **Giving up.** At most 32 rounds; a region that fails about 6 times is dropped **without a message** (551-572).
- A frame can be clamped to the screen with insets (437-470), dragged, resized, and have its place saved by the client.

## 3. Scale and the 768 high screen

- One unit is **1/768 of the screen height**, at scale 1, whatever the resolution or shape. Width follows the aspect ratio (WE:Base/Coordinate.cpp).
- A frame's scale multiplies its parent's and applies to its offsets and text (CSimpleFrame.cpp:1790-1812).
- The automatic scale is 768 divided by the height in pixels, at most 1 and **at least 0.9** (WC:Ui/GameUI.cpp:2198-2219). A chosen scale may go down to 0.64 (3957-3969).
- **The player's own scale** is off by default (`useUiScale` 0, `uiScale` 1.0: WC:Ui/GameUI_CVar.cpp:668-669). In the options it is a box, "Use UI Scale", and a slider from 0.64 to 1.00 in steps of 0.01 (`FrameXML/VideoOptionsPanels.lua:88`, `.xml:150-174`). The client itself refuses only what is under 0.64.
  Worked out: 1080 lines give 0.9, so one unit is 1.27 pixels: every one-pixel line is uneven unless it is snapped.
- Snapping to whole pixels exists, but only in some places, such as line heights and shadows (CSimpleTop.cpp:107-145).

## 4. Strata, levels, layers and draw order

The order, from back to front:
1. **Strata**, nine: world, background, low, medium, high, dialog, fullscreen, fullscreen dialog, tooltip (WE:Frame/Types.h:25-36).
2. **Level** inside the strata: a number; children are normally above their parent.
3. **Layer** inside the level: background, border, artwork, overlay, highlight (38-45). Highlight shows only under the mouse.
4. Inside a layer, **for all frames of the same strata and level together**: textures, then text, then special drawing such as models and scrolled content (WE:Frame/CSimpleRender.cpp:655-812).

- Textures in one layer are sorted by the *memory address* of the texture, to save draw calls (WE:Frame/CRenderBatch.cpp:18-42). Two overlapping textures in one layer have **no
  defined order**; authors must use another layer. 3.3.5a has no sub-layers.
- A "top level" window is raised when shown or clicked, if something covers it (CSimpleTop.cpp:808-831). Levels are then renumbered (750-804).
- **What is redrawn.** Each strata level and layer keeps its batch and rebuilds only when marked dirty (WE:Frame/CFrameStrataNode.cpp:45-82). Whole-screen redraw is otherwise cheap.

## 5. Mouse

- The frame under the mouse is found from the top strata down, highest level first, among visible frames that asked for mouse input (CSimpleTop.cpp:456-478). It becomes the mouse focus
  and gets enter and leave. A frame may shrink or grow its hit area with insets (CSimpleFrame.cpp:880-890). The shape is always a rectangle.
- Pressing a button **captures** the mouse: the same frame gets the release, wherever it is (CSimpleTop.cpp:907-953, 512-543).
- The hit test is repeated after layout changes even if the mouse is still (887-890).
- Drag starts after a small movement and sends "received" to the frame under the mouse on release (CSimpleFrame.cpp:925-939, 1062-1078). A second click within 300 ms is a double click (WE:Frame/CSimpleButton.cpp:813).
- A button fires on left release unless it asks for something else (1107). It fires only if the release is inside it.
- The wheel goes to the highest frame under the mouse that takes wheel input (CSimpleTop.cpp:548-585).

## 6. Keyboard, focus and key bindings

- There are three separate streams: **key**, **character** and **IME**. Each has its own list of interested frames by strata and level (CSimpleTop.cpp:264-394).
- A key press goes down the list until a frame takes it. That frame also gets the repeats and the release (359-364, 373-413). So closing a chat box while a key is held leaves no stuck key.
- Text focus is separate: one edit box at most, for the whole program (WE:Frame/CSimpleEditBox.cpp:112-134). There is **no general focus**: Tab between fields is written by hand on each screen (23 handlers).
- The world frame is last. It turns the key into text such as `CTRL-F` and runs the binding (WC:Ui/WorldFrame.cpp:2355-2414).
- **Bindings.** 273 commands under 14 headings, declared in XML with a small script each (FX:bindings.xml); 101 also run on release. A command may also be `SPELL x`, `ITEM x`, `MACRO x` or `CLICK frame`
  (WC:Ui/UIBindings.cpp:997-1105).
  - Sets: default, account, character, current (WC:Ui/Types.h:1476-1482). Separate left and right modifiers are possible (UIBindings.cpp:330-380). A longer combination falls back to a shorter one (1316).
  - A frame can **override** a binding for a while (280-330, 1618). Used for vehicles and by addons.
  - 16 "modified clicks" (self cast, focus cast, link to chat, split stack) are configurable as well.
  - The screen has two keys for each command, and says which command lost its key (AO:blizzard_bindingui/blizzard_bindingui.lua:140-150).
- **Casting is on release.** `ActionButtonDown` only draws the button as pressed; `ActionButtonUp` casts (FX:actionbutton.lua:15-43). `SPELL`, `ITEM` and `MACRO` bindings also wait for the release.

## 7. Text

- **Fonts.** FreeType makes glyphs at the exact pixel size, without hinting, **capped at 32 pixels** (WE:Gxu/GxuFontFont.cpp:62-100; WE:Gxu/IGxuFontGlyph.cpp:13). Larger text is stretched, so it is soft on 4K screens.
  One font at one size and outline style is one cache: up to 8 pages of 256 x 256, rows of glyphs, oldest thrown out (336-400; WE:Gxu/GxuFontTextureCache.cpp:349-415).
- The interface uses 5 font files mostly at 9 to 30 units, with normal or thick outline and a shadow offset (FX:fonts.xml). 225 named font styles are built from them by inheritance.
- **Shaping.** None. One code point is one glyph, plus kerning pairs (GxuFontFont.cpp:244-283). Enough for Latin, Cyrillic, Chinese, Japanese and Korean; not for Arabic, Hebrew, Thai or Indic scripts, or joined accents.
- **Wrapping** has rules for which characters may end or begin a line in East Asian text (WE:Gxu/GxuFontUtil.cpp, first function). Text too long ends in three dots (CSimpleRender.cpp:856-905). Options: maximum lines, no wrap, break inside words, indent.
- **Codes in text:** `|cAARRGGBB` … `|r` colour, `|H..|h..|h` link, `|T..|t` picture, `|n` line, `||` a bar (WE:Gxu/GxuFontMain.cpp:445 on). The alpha part of a colour is read and ignored.
  `|r` returns to the base colour; colours do not nest. Typed bars are doubled, so a player cannot type a code (CSimpleEditBox.cpp:2175-2190).
- **Edit box:** 3,122 lines, the largest widget. Word movement, selection, clipboard, history (Alt+arrows), password, numbers only, length in letters or bytes, several lines. A link counts as one
  character for the cursor. IME: composition drawn in the box, with its own list of candidates (1971-2015, 2336-2460).

## 8. Textures, backdrops, sweeps, bars, scrolling, animation, models

| Feature | How it works | Source |
|---|---|---|
| Texture | File or plain colour; four corner coordinates, so a part of a sheet can be rotated; blend (normal, add, modulate); tint; gradient; grey version by shader; tiling | WE:Frame/CSimpleTexture.h; CSimpleRender.cpp:2302, 2383 |
| Atlas | Mostly by hand: 1,040 coordinate sets written in the XML. The engine also packs small textures itself | CRenderBatch.cpp:68-72 |
| Backdrop | Tiled centre, plus a border from one strip of 8 tiles: 4 edges, 4 corners | WE:Frame/CBackdropGenerator.cpp:189-275 |
| Cooldown | A dark fan of 10 points redrawn from start and duration, an optional bright edge, then a flash of about 1 second | WC:Ui/CGCooldown.cpp:449-575 |
| Status bar | The bar texture is anchored to a part of the frame. Jumps to the new value, no smoothing | WE:Frame/CSimpleStatusBar.cpp, "OnLayerUpdate" |
| Scroll frame | One child, drawn through its own viewport, so it cannot share batches; clicks clipped to the frame. Scroll range from the bounds of all children | WE:Frame/CSimpleScrollFrame.cpp:225-350 |
| Long lists | Not in the engine. Scripts reuse a few buttons and refill them while scrolling | FX:hybridscrollframe.lua |
| Message frame | Lines with a time, fading; new line on top or bottom. The scrolling one keeps lines, colours by id, and links | WE:Frame/CSimpleMessageFrame.cpp:348 |
| Animation | A group plays animations in order steps 1-100; repeat or bounce; start and end delay; four easing curves. They *add* to the base position and alpha | WE:Frame/CSimpleAnim.cpp:50-64, 521-531; CSimpleAnimGroup.cpp:972-1050 |
| Model | Draws a model in a viewport inside the frame, with its own scene, camera and light, after clearing depth | WE:Frame/CSimpleModel.cpp:413-485 |
| Portrait | A picture of a unit rendered to a texture [guess: from names only] | WC:UIUtil/PortraitButton.cpp |

Animations came late: the files contain only 16 animation groups, while 185 `OnUpdate` handlers in XML and 87 set from Lua move things by hand.

- **The shield on a cast bar** (`notInterruptible` of `UnitCastingInfo` and `UnitChannelInfo`). The client works it out by itself (`ProcessCastNotInterruptible`, 0x007262E0): it is set when the spell's
  `PreventionType` is not 1 (silence), as with every bodily blow, or when immunities of the caster cover every school that the watcher can interrupt or silence. A watcher without any interrupt or silence never sees it
  (`IsCastNotInterruptible`, 0x0071AB20). The bar then shows `BorderShield` instead of `Border`, and keeps its colour (FX:castingbarframe.lua:103-114). Plates do the same (`CGNamePlateFrame::SetCastBarValues`).
  One's own bar is made with `showShield` false (FX:castingbarframe.xml). **Ours:** grey instead of a shield, on one's own bar too, and for whoever has no interrupt at all. An enemy with a silence sees it only when the spell itself is the reason, as in WoW. Like WoW we count only the aura 27 (`silence`) there, not a stun or `pacifySilence`.

## 9. Templates, names and load order

- A node marked `virtual` is stored by name; `inherits` applies one or more of them in order, then the frame's own settings (FrameXML.cpp:366-389; CSimpleFrame.cpp:703-756). Chains are allowed.
- `$parent` in a name is replaced by the parent's name: 5,056 uses. Every named widget becomes a **global variable**, and scripts find parts by joining strings: 2,886 uses of `_G[...]`.
  `parentKey`, which stores the child in the parent's table instead, exists but is used 255 times.
- Files load in the order of a list (`.toc`). 24 parts load only when first opened. Frames are created when the file loads, even if never shown.
- Handlers run in this order: settings, children, `OnLoad`, `OnShow` (CSimpleFrame.cpp:1324-1364). An error in one handler is reported and the rest continue.

## 10. Events and functions

- **Events:** 722 slots, 647 filled, **606 different names** (WC:Ui/Types.h:794-1449). Audit 6 counted the slots. The login screens have about 42 more. The files register 548 names.
  - By subject: chat and voice 122, items and trade 101, groups, guilds and calendar 88, own character 83, quests and world 67, units 62, action bars 23, pets and vehicles 19, other 41 (our grouping by prefix).
  - A misspelt event name is accepted and never fires. `ZONE_UNDER_ATTACK` and `PET_TALENT_POINTS_CHANGED` are registered by the real files and exist in no list.
- **Functions:** 2,911 table entries with 2,698 different names.

| Subject | Functions | Subject | Functions |
|---|---:|---|---:|
| Widgets and animations | 562 | Calendar | 95 |
| Units, target, general game | 489 | Tooltip | 69 |
| Items, mail, trade, auctions, crafting | about 285 | Help and game masters | 55 |
| Spells, bars, macros, keys, pets, talents | about 270 | Movement, camera, sound, video | 112 |
| Quests, map, achievements | about 260 | Login, realm, characters | 172 |
| Chat, friends, guild, voice | about 260 | Lua additions, combat log, commentator, rest | about 80 |
| Groups, battlegrounds, arenas | about 210 | | |

## 11. Secure actions

The rules are in [audit 6](audit-6-social.md) §19. What the toolkit itself needed for them:
- A changed Lua that carries the name of the addon with every value and function; it appears in frame loading, templates, attributes and even the history lines of edit boxes.
- **Protection spreads through layout.** A protected button also protects its parents and every region it is anchored to (CLayoutFrame.cpp:509-518, 656-701), or an addon could move it by moving an anchor.
- **Attributes:** typed values on a frame that D or protected script reads at click time. Choice by modifier and mouse button. 16 action kinds (FX:securetemplates.lua:284 on).
- A limited script language inside the script language, for addons that must act in combat: 910 lines in `securehandlers.lua`, about 4,050 lines for the whole system.

## 12. Settings and options screens

- **438 settings (CVars)** with name, help text, default, category, flags and a callback. 217 are game, 72 graphics. Values are text. The interface names 274 of them. Where they are stored: audit 6 §21.
- Two sets (account, character) for settings, keys and macros. Addons save any global Lua table they name in their list file (WC:UIUtil/AddOns.cpp:1272-1289, 1552-1625), as Lua source that is **executed** on load.
- **Options screens are the largest part of the interface**: about 17,700 lines for 266 check boxes, 41 sliders and some menus. Nearly every line is position and text.
- The login screens have a **copy** of the video and sound screens (GX:videooptionspanels.xml, GX:audiooptionspanels.xml).

## 13. Login and character screens

- A second interface: 23,700 lines, own script functions and events, own widget tree. Same toolkit, same templates copied (GX: `gluetemplates.xml`, `gluefontstyles.xml`).
- One screen visible at a time, set by name. Backgrounds are models in a special widget with fog and light (WC:Glue/CSimpleModelFFX.h:33). The flow is in audit 6 §24.
- A change of the window's shape destroys and reloads the whole interface (WC:Glue/CGlueMgr.cpp:664-670).

## 14. Localisation

- 8,999 strings for the game and 874 for login, each a global variable, one file for each language. 1,435 have values to fill in; 239 of those number them, so a translator can change the order.
- Plural: three rule types in code, chosen by language, with keys ending in `_P1` and so on; female forms end in `_FEMALE` (WE:FrameScript/FrameScript.cpp:197-223, 1171-1212). Also `|4one:many;` inside text (78 uses).
- Languages may replace fonts and move things: one file runs before all screens and one after (FX:localization.xml, FX:localizationpost.xml). Fixed-size text boxes make this necessary.

## 15. Accessibility in 3.3.5a

- **One colour-blind switch.** It does not change colours; it adds words or signs: reaction and quality in tooltips, requirement text, signs on tooltip lines, coin letters, combo points, debuff types (WC:UIUtil/Tooltip.cpp:203, 1857, 3363; FX:buffframe.lua:168).
- Others: interface scale, chat text size, subtitles, key bindings, inverted mouse, a switch for the glow at death. No text size elsewhere, reduced motion, screen reader or remapping of colours. 3.3.5a can bind joystick buttons in code; no screen for it.
- Colours that carry meaning are Lua tables that no setting can reach: power (FX:unitframe.lua:3-12), debuff type (FX:buffframe.lua:16-20), reaction (FX:reputationframe.lua:4), class (FX:constants.lua:54).

# Part B. Measured: what is really used
## 16. Size

| Part | Lua | XML | | Screen | Lua + XML |
|---|---:|---:|---|---|---:|
| FrameXML | 86,287 | 72,204 | | Options, all | 17,725 |
| Load on demand | 24,560 | 21,961 | | Chat | 12,208 |
| Login | 9,903 | 13,824 | | Common templates, tooltip, menus, dialogs | 12,534 |
| **Total** | **120,750** | **107,989** | | Calendar | 7,923 |
| | | | | Arena, score and battleground windows | 7,655 |
| | | | | Achievements | 6,291 |

| Our slice, in WoW | Lua | XML | Engine functions | Events |
|---|---:|---:|---:|---:|
| Action bars | 1,532 | 1,634 | 55 | 40 |
| Unit frames, buffs, pet | 3,758 | 2,391 | 90 | 67 |
| Cast bar | 341 | 114 | 3 | 11 |
| Combat text | 611 | 54 | 10 | 9 |
| Error text, raid warning | 156 | 86 | 1 | 6 |
| Key binding screen | 354 | 554 | 14 | 0 |

## 17. Widgets and attributes

56,262 XML elements. Widget nodes: Button 1,973, Frame 1,542, CheckButton 723, Slider 131, ScrollFrame 115, StatusBar 86, EditBox 59, Cooldown 18, tooltip 17, ScrollingMessageFrame 14, SimpleHTML 11,
under 10 each of all others. Regions: Texture 2,188, FontString 1,396, button textures about 900.

| Measure | Result | Meaning |
|---|---|---|
| Anchors for each region | 1: 6,312; 2: 478; 3 or 4: 27 | Layout is simple; a general constraint solver is not needed |
| Point used | TOPLEFT 40%, LEFT 14%, TOP 10%, the rest 36% | All nine are used |
| Anchored to | another named region 52%, the parent 48% | Sibling anchors are essential |
| Relative sizes | 0 | Never used. Offsets and sizes in units are enough |
| Frames that inherit a template | 3,406 of about 4,700; 463 virtual frames | Templates are the main tool |
| Layers | background 618, artwork 491, overlay 210, border 138, highlight 4 | Five layers are enough |
| Blend | normal 2,049, add 139 | Two blend modes |
| Handlers | OnLoad 1,429, OnClick 908, OnEnter 440, OnLeave 425, OnShow 317, OnEvent 278, OnUpdate 185, OnHide 175, value changed 98 | Nine cover 88%; about 50 kinds exist |
| Methods called | Hide, Show, SetText, GetName, SetPoint, RegisterEvent, GetParent lead; 355 different names | About 40 carry most of it |

**Enough for nearly everything:** Frame, Button, CheckButton, StatusBar, Slider, ScrollFrame, EditBox, Cooldown, tooltip, message frame, Texture, FontString, backdrop, templates and strata.
**Rare, can wait or be dropped:** SimpleHTML, ColorSelect, MovieFrame, Path animation, control points, tabard and dress-up models.

# Part C. Our design
## 18. What we have, and what is missing

The contracts between interface and game (view model, event, action, live widget, condition) are in [ARCHITECTURE 3.3](../../ARCHITECTURE.md#33-ui-scripts). They avoid a real fault: WoW's bars poll the range five times a second for each button (FX:actionbutton.lua:465-488).

| Subject | Today | Still missing |
|---|---|---|
| Draw order | Nine strata, levels, five layers, and inside a layer the order of the rows | Levels that follow the parent, raising a window |
| Layout | Nine points, at most two anchors, to the parent or a sibling, stretch. A loop or a missing anchor is an error that names the widget | Clamping to the screen |
| Scale | 768 units and WoW's automatic scale; whole pixels | A scale and a text scale chosen by the player |
| Widgets | Frame, picture, text, bar, sweep | Button, check box, slider, scrolling, list, edit box |
| Text | Named styles with outline and shadow, wrapping at spaces. FreeType makes the glyphs when the program runs | Coloured spans, wrapping in East Asian text, text ids for translation |
| Colours | Named rows in `colours`; scripts and code never write a number | The player's own choice for each |
| Mouse | `contains`, used for tooltips only | Hit test, capture, enter and leave |
| Keys | Physical keys; all are released when the window loses focus | Bindings, focus, characters and IME as separate streams |
| Templates, scripts, animations, windows | None | All. Animations as WoW's set: alpha, move, scale, rotate, in ordered steps |

The table of ARCHITECTURE applies: `ui` knows no game word; cooldown, cast bar and nameplate are put together in `client`.

## 19. Should we load FrameXML?

**Decided: no.** We copy WoW's widget model and names, and write our own screens.

- Running the files needs at least 371 engine functions for bars and frames alone and 1,739 for all, Lua 5.1 with Blizzard's changes (`setfenv`, `newproxy`, `table.getn`), and screens that poll. We may not ship them, so all would have to be replaced.
- An offline tool could still turn FrameXML's *layout* (sizes, anchors, textures, templates) into rows as a local stand-in. It is not built, and nothing needs it.

## 20. Rules for our toolkit

**Order in each frame:** input → actions and bindings → view models and events → script handlers → live widgets and animations → layout → hit test again if anything moved → draw list. Layout runs once, at a known place.

- Unknown events, styles, colours, text ids and properties are errors, not silence.
- One focus object for keys and text. The game's bindings are the last listener. If focus is lost, the window deactivates or a screen closes, every held key is released.
- **Cast on press** (built), unlike WoW.
- Bindings use the physical key and show the name from the player's keyboard layout. Combinations, mouse buttons and wheel count as keys.
- Batching may merge neighbours only; it may not reorder.
- Nothing is created for a screen before it is first opened.
- Motion uses elapsed time, never a step for each frame.

# Part D. What to build
## 21. Order

The next five pieces are in [audit 28](audit-28-ui-and-social-hub.md): clicks, plates, keys, talents, settings. Then text input with IME and links for chat, lists that reuse their rows for the score board, movable frames, minimap, portraits.

## 22. Settings and keys as data

**Settings** are D structs with typed, named fields, a default, a range, a scope (computer, account, character) and a version; not text variables. The options screen is **generated from them**: a check box for a bool, a slider for a range. WoW needs about 17,700 lines for that.
IME on Linux means XIM or IBus **[guess: not studied]**.

## 23. Accessibility minimum for the slice

Our proposal; only the fixed outline, shadow and cooldown numbers exist today.

1. Every command can be rebound, including mouse buttons and modifiers; two keys each; no fixed keys except Escape.
2. Colour is never the only sign. Friend or foe also has a different name style or mark; debuff type has a letter or border shape; a cast that cannot be interrupted has a shield.
3. Chosen colours for friend, foe, own, each power, each debuff type and each class; three ready sets for red-green and blue-yellow blindness.
4. Interface scale 0.64 to 1.5, and a **separate text scale**. No text under 12 pixels on screen.
5. Switches: less motion (shake, flashes), fewer floating numbers, hold or toggle for held actions. No flashing above 3 times a second.
6. All text goes through text ids and styles, so a screen reader can be added later.

## 24. Flaws in WoW to avoid

1. Cast on release: adds the length of the key press to every reaction.
2. Global names for every widget; parts found by joining strings.
3. Motion tied to the frame rate: the cast bar loses 0.05 alpha for each *frame* (FX:castingbarframe.lua:1, "OnUpdate"), so it vanishes in 0.14 s at 144 frames a second and 0.33 s at 60.
4. Undefined order of textures in one layer; layout that gives up in silence; misspelt events that never fire.
5. About 270 per-frame handlers; one on the root frame calls eight unrelated systems (FX:uiparent.xml).
6. A spell press that depends on which of several bar frames is *visible* (FX:actionbutton.lua:17-23). State must come from the game, not from the picture.
7. Meaningful colours in code, settings as untyped text, and saved data that is a program.
8. Two copies of templates and options for login and game.
9. Text in fixed boxes: translation then needs code for single languages. Let boxes grow or cut off with dots, and test with text 40% longer.
10. Glyphs capped at 32 pixels.

## 25. Tests still to write

- **Input:** a list of events in, a list of calls out: top frame wins, capture on press, release outside, key held while focus closes, window focus lost, double click at 299 and 301 ms.
- **Bindings:** conflict, fallback from `SHIFT-1` to `1`, save and load, unknown command refused.
- **Screens:** the same screen at 720, 1080, 1440 and 2160 lines, 4:3 to 32:9: nothing outside, no text cut off. Once with long text and once for each colour set.
- **Cost:** plates for twelve players, team frames and 40 auras changed in each frame, with no GC allocation.

# Part E. Decisions and limits
## 27. Open decisions for the user

1. **Font.** WoW's Friz Quadrata is licensed and cannot ship. Suggest a free one, such as Noto Sans or Inter.
2. **Languages.** Suggest English only, with text ids from the start, so that Latin, Cyrillic and East Asian text stay possible. Right-to-left languages not planned.
3. **Class colours on nameplates by default?** Suggest yes; PvP players add them anyway **[guess]**.
4. **Casting on release as a setting?** Suggest yes.

## 28. Not checked

- Nothing was run. The original client was not started, and no screen was compared with its XML.
- Read in detail: layout, strata, mouse and key routing, templates, bindings, the frame and status bar classes. Read in part: text, edit box, animation, button, models, cooldown. Only listed: HTML, colour wheel, movie, message frames, tooltip layout, minimap, portraits.
- Text width rules for mixed pictures and links, the two versions of text scaling, and how a font change spreads were not followed to the end.
- Function and event counts are text searches over the decompilation. The grouping by subject is ours; a few names appear in two groups. Addon functions are not included.
- 371 engine functions for bars and frames is a **lower** limit: calls through tables, strings and templates were not followed.
- IME, clipboard and keyboard layout code in the OS layer, joystick bindings, stereo display code. Other languages: only the English files exist in this client. Right-to-left and shaping needs are general knowledge, not from a source.
- The contrast, flash and text-size numbers in section 23 are from general accessibility practice **[guess]**; no guideline was opened for this report.
- The cost of our draw list with twelve plates was not measured. Newer WoW interface code was not looked at.
