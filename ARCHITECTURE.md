# Engine architecture

A game engine and game in D, written from scratch: OpenGL for rendering, our own platform layer for
Linux (X11/GLX, ALSA) and Windows (Win32/WGL, WASAPI). No SDL, no GLFW, no FMOD.
The one embedded third-party library is Lua 5.4, for UI scripts.

The structure is informed by the [WoW 3.3.5a decompilation](https://github.com/bloodfangx/wow-3.3.5-decomp)
(commit `20f9120`), which shows both what to copy and what to avoid. References such as
`Net/NetClient/NetClient.cpp:414` are paths under its `WoW/Source/` or `Engine/Source/`.

Words used strictly here: **must** and **must not** are rules a build check enforces or a reviewer rejects.

## 0. What the reference teaches

WoW's source has two halves. `Engine/Source` is mostly layered: math (`Tempest`) knows almost nothing,
the GPU layer (`Gx`) sits on it, then fonts (`Gxu`), models (`Model2`) and widgets (`Frame`). `WoW/Source`
is one knot. Counting `#include` lines between modules:

| Pair | One way | Other way |
|---|---:|---:|
| `Ui` and `Object` (game entities) | 470 | 155 |
| `UIUtil` and `Object` | 55 | 34 |
| `Object` and `WorldClient` (world renderer) | 46 | 20 |
| `Magic` (spells) and `Ui` | 17 | 55 |
| `DB` (data tables) and `Object` | 26 | 170 |

| Copy this | Where |
|---|---|
| One GPU interface; the API behind it is replaceable | `Gx/CGxDevice`, with D3d, D3d9Ex and OpenGL backends |
| OS code in its own directory per system, behind shared headers | `Os/Win32`, `Os/Win64` |
| Network threads queue events; the main thread drains them | `NETEVENTQUEUE::AddEvent` / `Poll` |
| File reads are queued to worker threads, with priorities | `Services/AsyncFile.h` |
| A model's shared data is separate from its instances | `Model2/M2Shared.h`, `M2Model.h` |
| Game data is typed tables, looked up by id | `DB/WowClientDB.h` |
| The UI learns of changes through named events | `FrameScript_SignalEvent` |

| Avoid this | Where |
|---|---|
| Transport knows game objects and login screens | `NetClient.h` includes `Object_C.h`; `NetClient.cpp:414` calls `CGlueMgr` |
| UI code builds packets by hand | about 270 `ClientServices::Send2` calls in `Ui`, e.g. `Ui/CalendarEvent.cpp:547` |
| UI code registers packet handlers | 210 `SetMessageHandler` calls in `Ui` |
| UI code opens archive files | `Ui/MinimapFrame.cpp:972`, `Ui/WorldMap.cpp:194` |
| Entity code sets render state and draws | `Object/ObjectClient/UnitMissileTrajectory_C.cpp:575-656` |
| Engine code includes game code | `Model2/M2Model.cpp:38-39` looks up the game's animation table |
| Each data record reads itself from the archive, field by field | `DB/Rec/MapRec.cpp`, 66 separate reads |
| Parsers cast file bytes to structs, trusting chunk sizes | `CMapObj::Load`, `WorldClient/MapObjRead.cpp:58` |

Every prohibition in section 4 comes from one of these.

**Using the reference.** The repository has no licence file and reconstructs a proprietary binary. Learn
structure from it; do not copy or translate its code. The same care applies to dmangos: it is
AGPL-3.0-or-later and partly derived from other projects, so check `PROVENANCE.md` before moving a file here.

## 1. Modules

One repository, one dub package per module, one directory each.

| Module | Owns | Does not own |
|---|---|---|
| `core` | Math, how something built is placed in whole numbers (`core.placing`), byte readers and writers, ids, logging, simulation time, seeded random numbers, table attributes and the reader for text tables; later the job queue and input event types | Anything that calls the OS |
| `platform` | Window, GL context, input, audio device, sockets, files, threads, time | Mixing, drawing, packet meaning |
| `scene` | The plain data handed to the renderer each frame: cameras, instances, lights, 2D draw lists, font metrics | Any behaviour |
| `gpu` | The only OpenGL calls: buffers, textures, shaders, pipelines, passes | What a mesh or a character is |
| `assets` | **Asset pipeline, run time:** virtual files, our cooked formats, async loading, caching, data tables | GL objects, third-party formats |
| `formats` | **Asset pipeline, offline:** importers for WoW's MPQ, DBC, BLP, M2, WMO and ADT as long as its files stand in for ours; glTF, PNG and WAV for our own | Anything shipped in the game |
| `render` | **Renderer:** culling, sorting, materials, shadows, terrain, particles, 2D pass, GPU asset cache | Game state, UI layout |
| `audio` | Mixer, voices, 3D panning, streaming | Choosing which sound an event makes |
| `net` | **Network, transport:** connections, framing, channels, encryption, statistics | Message meaning |
| `protocol` | **Network, messages:** message structs, opcodes, the generated serializer, and what a name may look like (`protocol.names`), which both sides check | Sockets, game rules |
| `ui` | **UI:** widgets, layout, focus, text editing, animation, draw list output | Game state, packets, GL |
| `script` | The Lua VM behind a D interface: states, calls, limits, error capture | Widgets, game concepts |
| `uiscript` | **UI scripting:** widgets, events and view models exposed to Lua | Widget behaviour, rules |
| `game` | **Game logic:** entities, movement, combat, abilities, collision, AI. Deterministic, fixed step | Everything outside the simulation |
| `content` | Scripts for the few spells, creatures and bosses that rows cannot express; see [GAMEPLAY.md](GAMEPLAY.md) section 5 | Rules anyone else needs |
| `uimodel` | The structs shared by `client` and UI scripts: view models, events, queries, actions | Behaviour |
| `client` | Joins them: prediction, interpolation, input to intents, game events to effects, UI view models | Rules |
| `store` | Database connections, transactions, typed queries | What the data means |
| `auth` | Accounts, sessions, codes by mail, signed tickets. `auth.tickets` is the only part of it that a gate uses | Anything of the game |
| `cluster` | Links between nodes, placement, generated service calls | Game rules, client connections |
| `server` | Sessions, authority, visibility, saving: see [SERVER.md](SERVER.md) | Presentation |
| `apps` | `main` for `game`, `server`, `cook`, `studio`: creates things, wires them, runs the loop. Also `rehearse`, a tool that plays client and server over a simulated bad connection and measures it | Logic |

The server and offline game call `game.movement.stepBody` through `game.space.move`. Owner prediction and replay
call it through `game.control.predict`. Inside the air step, private `airVelocity` handles horizontal input before
`fly` applies gravity and contact response. The collision map is shared, and one that players build changes only between two steps. The client never advances a second body
from animation or from a visual correction. See the [movement audit](docs/audit/movement-foundation.md).

A second jump in the air is a takeoff in the same step. Whether it is used is a bit of the body (`Body.airJumped`), which the server
tells with the medium (`MoverFlag.airJumped`), so that prediction and a new entry begin from it. The same holds for a path begun in the air
(`airTravelled`). The steps that a remembered press and an edge still count are in `Self`, for the owner alone.

Before deciding whether a new cast needs to wait for movement, the game and client may
ask `game.movement.canTakeOff` about a requested jump. It shares the medium and takeoff
checks with `stepBody`. It applies no impulse and advances no trajectory. Only the result
of the actual step proves takeoff.

### Platform backends

Chosen at compile time with `version (linux)` and `version (Windows)`. Both export the same names and a
`static assert` checks them against one required shape. There is no run-time interface: only one can exist
in a build.

| Service | Linux | Windows |
|---|---|---|
| Window, input | Xlib, XInput2 for raw mouse (Wayland through XWayland) | Win32, Raw Input |
| GL context | GLX, 4.5 core | WGL with `wglCreateContextAttribsARB` |
| Audio device | ALSA, `libasound.so.2` opened with `dlopen` | WASAPI shared mode |
| Sockets | non-blocking, `poll` | Winsock, `WSAPoll`; an outgoing connection is watched with `select` |
| Glyphs | FreeType of the system | the same code (`freetype.d`), FreeType beside the program |
| Gamepad | evdev | XInput |

**The window on Windows has a thread of its own**, because Windows holds whoever owns a window for as long as its title bar is dragged. That thread only gathers input; drawing stays on the main thread.

**Threads.** Only `platform` may use `core.thread`. Work that may take long goes to a `platform.worker`: one thread that does one job after the other, with a queue in and a queue out. Whoever gives it work
never waits for it. What was given or taken belongs to the other side from then on, and nobody changes it any more. What the work throws comes out where its results do.
Work that nobody can go on without, and that falls into many like pieces, goes to `platform.crew`: `together` does them on up to eight threads and comes back when all are done. Only while a place is loaded, never in a picture or a step of `game`. A piece
touches nothing that another one changes, and asks for memory seldom: the threads wait for each other wherever they ask for it.
**Collecting memory** stops every thread for longer than a picture may take, so in `studio` and `server` only `platform.memory` does it: once there is something to win and nothing moves, or at 1 GB in all. `client.quiet` says when nothing moves.

The audio device knows nothing of mixing. It calls back for samples:

```d
alias FillAudio = void delegate(scope float[] interleaved) nothrow @nogc;
```

### Starting point

An empty directory. No code, assets or formats come from earlier engine attempts; every module is written new
against this file.

## 2. Dependencies

A module may import **only** what its row lists. Anything absent is forbidden.

| Layer | Module | May import |
|---:|---|---|
| 0 | `core` | (nothing) |
| 1 | `platform` | `core` |
| 1 | `scene` | `core` |
| 1 | `protocol` | `core` |
| 1 | `game` | `core` |
| 1 | `script` | `core` |
| 1 | `uimodel` | `core` |
| 2 | `assets` | `core`, `platform` |
| 2 | `gpu` | `core`, `platform` |
| 2 | `net` | `core`, `platform` |
| 2 | `store` | `core`, `platform` |
| 2 | `ui` | `core`, `scene` |
| 2 | `content` | `core`, `game` (only `game.scripting`) |
| 3 | `render` | `core`, `scene`, `assets`, `gpu` |
| 3 | `audio` | `core`, `platform`, `assets` |
| 3 | `cluster` | `core`, `net` |
| 3 | `formats` | `core`, `assets` |
| 3 | `uiscript` | `core`, `scene`, `ui`, `uimodel`, `script` |
| 3 | `auth` | `core`, `platform`, `net`, `protocol`, `store` |
| 4 | `client` | `core`, `scene`, `assets`, `audio`, `net`, `protocol`, `ui`, `uimodel`, `uiscript`, `game` |
| 4 | `server` | `core`, `assets`, `net`, `protocol`, `game`, `store`, `cluster` |
| 5 | `apps` | any module; only `cook` and `studio` may import `formats` |

Imports always point to a lower layer, so there are no cycles. A package depends on every module in its row that exists already.

```
                           apps
              ┌─────────────┼──────────────┐
           client         server         (cook, studio)
   ┌───┬─────┼─────┬────┬─────┐               │
  ui  game protocol net audio assets       formats
   │                                          │
 scene ◄───────── render ─────► gpu         assets
                     └────────► assets
            everything ─────► core
```

(The table is authoritative; the picture leaves some arrows out.)

### How the separated modules still cooperate

| Need | Route |
|---|---|
| Draw the world | `client` reads `game`, fills a `scene.Frame`; the app passes it to `render` |
| Draw the UI | `ui` returns a `scene.DrawList`; the app passes it to `render` |
| Click a button that casts | The Lua handler requests an action; `uiscript` queues its id; `client` turns it into a `game` intent and a `protocol` message |
| A packet changes the world | `net` gives bytes; `protocol` decodes; `client` applies the result to `game` |
| A hit makes a sound and a flinch | `game` appends a `GameEvent`; `client` maps it to an audio cue and an animation |
| Rules need spell data | `game` declares the record type; `client` or `server` loads the table and passes it in |
| Rules need the collision map | `game` declares its type and decoder, using only `core`; `assets` loads it; `client` and `server` pass it in |
| Players build a world | `core.placing` says how a piece stands, in whole numbers, for the rules, the wire and the saving. `game.builtmap` makes it solid: a `CollisionMap` over the island's own with `game.blocks` on it, 16 yards each, of which a change makes only the touched ones anew. Server and client call it with the same steps, so both walk over the same. `game.building` has the limits, the groups and undoing, `game.solidload` weighs what is solid before a change is accepted, and `game.guestwork` keeps by piece what guests did, for the owner to undo |
| An encounter needs its script | `apps` passes the list from `content` to `server`; `game` calls it through `game.scripting` |
| Low-level code must notify upwards | It returns a value or fills a queue. It never calls up |

`protocol` and `game` do not know each other. `client` and `server` translate between message structs and
simulation types. That costs a few mapping functions and lets the wire format and the rules change separately.

### Inside `client`

WoW's `GameUI.cpp` grew to 8,247 lines because everything on the client had one home. These are separate from the start, and `checkdeps` treats each as a module:

| Part | Owns |
|---|---|
| `client.state` | Login, characters, loading, world |
| `client.standing` | The handlers of `client.state` for the connection and for what only the player hears: answers to casts and cooldowns. Mixed into the same struct, because `Dispatcher` takes every handler from one; its overloads join by `alias on` |
| `client.unitnews`, `client.movenews`, `client.castnews`, `client.areanews`, `client.goodsnews` | The other handlers, mixed in the same way: units and what is on them; movement; casts and blows; the place, its match or mission and what is said there; what the player owns, wears and may show |
| `client.online` | Drives an open connection and the existing client state. Translates commands and messages and advances the match view. When the area it already shows is told anew, for the next round, it answers at once, keeps the last picture until all is there, and keeps the held keys |
| `client.commands` | What the player's commands become on their way to the server, and what its answers mean for what was shown at once |
| `client.onscreen` | Fills the `ScreenView` of an open connection, to which every subject adds its part, and says who has a place in it when somebody comes or leaves |
| `client.entrance` | From the start of the game to the world: the screens for login, code, password and character, one question at a time to `auth` (`entrance.caller`), and an open `Online` that waits for a class. The program keeps it for as long as it runs: after a logout or a lost server `comeBack` leads there again with the token, and the program makes everything that belongs to one stay in the world anew. Its words are rows. The app gives it the lines and keeps the token. `entrance.screens` has what each screen shows, `entrance.form` its lines and buttons with the keyboard and the pointer, and `entrance.sheets` paints it. What stands behind it is the program's: it asks `shownClass` and `shownColour` |
| `client.social` | What one does with others: looking for a match, speaking to somebody, whose names one reads, what was said on its way between connection and chat, and the frames of the party where there is no match |
| `client.together` | The party as the server told it, what the player is asked and for how long, and whether a match is looked for |
| `client.errand` | A mission as the server told it: its stage, the missions that wait in the village, the way to places on the sheet at a gate, what was won, and the answers to it. `errandrows` has its words, `goalstrip` draws what is to be done, `papermap` the sheet |
| `client.goalguide` | Where the player has to go for the open goal, from its row alone, how far it is, and whether they get any further. `footways` finds the way on foot, a little in every picture, `goalflame` draws the flame there, `announcer` says a new goal once |
| `client.using` | The use of an object: whether one is near enough, the request, and why it came to nothing. The picture is `client.view.things`, which also finds the thing under the pointer |
| `client.goods` | What the player owns. `keeper` makes the view and sends the wishes, `bagwindow`, `character`, `wardrobe` and `sets` are the windows, `cell` is one place in them, `tip` the tooltip, `shimmer` the light on a line of its own, `rows` the tables. They only gather wishes and show nothing as done before the server says so |
| `client.forge` | The window of the forge: the choices with one's own body, `written` a line that one writes, `strikes` the three blows |
| `client.builder` | The tool with which players build a world of their own. `site` is the world as the tool sees it, whether it lives only here (`AloneSite`) or on a server (`served`, which shows a wish at once and takes it back when refused). `tool` is what is chosen, held and done, without a picture; `handles`, `picking` and `fitting` are its geometry, `flying` its view, `held` what is dragged while others change it too, `drawing` what a stroke of ink means, with `stroke` the ink, `line` what stands along it, `eraser` what it takes away, `footing` the floor under it and `rising` how several come at once, `window` and `rights` its windows, `keylist` the keys, `hints` the one line of advice and the note at the pointer, `paper` what they are drawn on, `rows` its words and keys. It has its own `Ui`, and while it is open the HUD draws only names, chat, questions and errors |
| `client.worlds` | Brings what the server says of such a world to the tool, and the tool's wishes to the server |
| `client.chat` | The chat. `writing` is the line that the player writes and what it means when sent, without a picture; `window` shows the lines; `bubbles` hang over whoever speaks; `people` is the window with friends and the ignored; `rows` has every word of it |
| `client.play` | Joins actions, targeting and presentation. Returns commands immediately to their caller and queues notices for the app |
| `client.predict` | The input ring, replay and smoothing; the predicted cast bar, global cooldown and swing of own instant attacks |
| `client.predict.gliding` | What is drawn of the player's own unit between two steps: the step that has begun, as far as time has gone, and what a changed key left over |
| `client.predict.jumps` | Original sampled jumps, their outcomes and the two owner reports waiting for reliable delivery |
| `client.predict.snapshots` | Decodes the owner movement state and the position and medium shared with spawns and remote movers |
| `client.predict.feedback` | Separates submission from prediction. Reports which casts to show, confirm or undo. Has no sound, HUD or animation calls |
| `client.view` | Interpolated positions of other units, animation choice |
| `client.view.showing` | Inputs to the animator for one unit. Associates the owner’s takeoff and landing with one flight across replay |
| `client.view.channel` | One animation clip, its clock, blend and markers. The animator chooses and combines clips |
| `client.view.bodystrain` | How far its own effort bends each body now, by the rows of `body_strains`. Pairs a spell's contact with its damage. Knows no spell. Never feeds movement or range |
| `client.view.reaction` | How whoever is hit shows it, by the rows of `hit_reactions`: light, heavy or thrown, and from which of four sides. Stops nothing |
| `client.view.bearing` | How a class carries its weight, and what its own auras make of that, by the rows of `class_bearings`. Never feeds movement |
| `client.view.carriage` | The three above for one body, added up to one bend |
| `client.view.bentpose` | Bends the finished pose and sets both feet back on the ground |
| `client.view.locomotion` | Selects the base clip and variation, carries stride phase, turns the hips and counts foot contacts. Uses the animator's random stream. The animator retains combat playback, hit pauses and layering |
| `client.view.travel` | Ordered horizontal travel for one visible body. Consumes new steps, fractions of offline steps or estimates from Track. Survives display renumbering with the actor. Never feeds movement or eligibility |
| `client.view.visuals` | Selects kits from spell rows. Tracks the cast already shown, its release and contact feedback |
| `client.view.attachments`, `client.view.effects` | Resolve points on the posed body and build the shapes in the frame |
| `client.view.missile` | Releases projectiles from animation markers and tracks flight until the hit message |
| `client.zones`, `client.view.zones` | What the server says about the ground, with the time left for the player's next step; its picture |
| `client.sides`, `client.beside`, `client.blades`, `client.growing`, `client.hanging` | What stands beside the player's own body for a power, for marks or for what is stored, and panels for a warning |
| `client.view.signatures` | The shapes that belong to one ability alone |
| `client.view.limbs` | Forearms that have become something else: the points of a whip and a drill |
| `client.rings`, `client.bossbar` | The ring of teeth over whoever learns, and a creature's bar across the top. Both fill their own view from the rules |
| `client.lasting` | On a button, how long what it left on the target still lasts |
| `client.pages` | What the talents and the stats show, read from the rules and the looks |
| `client.bookrows` | The rows of the spellbook: the category of each ability (`spell_categories`), the words and the sign of each category (`category_looks`), and what sets up what where no rule says so (`spell_combos`). `checkBook` refuses an ability of a player without a category when the tables are loaded |
| `client.bookpages` | What the spellbook shows of a unit: its abilities by category, the signs for what else they do, the notes and the combos. Made again only for another class or other talents |
| `client.combos` | Which abilities set up which, read from the rules, the strongest bonds first and at most five for each |
| `client.view.states` | Follows aura slots, ticks and removal reasons for persistent effects |
| `client.view.shapes` | Builds crystals and spikes from their rows and body points |
| `client.view.outbreak` | Light that breaks out of a body, and what breaks out of the ground when a place strikes |
| `client.view.bodies` | The size and colour of each body now, by the rows of `body_changes` |
| `client.view.matter` | Rocks, smoke, flames, cracks, waves, balls and bolts, from a row, a place and an age. Afterimages are the bodies themselves, as instances with an `echo` |
| `client.view.duelflags`, `client.returnline` | The flags of duels, the line of their border near the player, and the warning beyond it |
| `client.view.airjumps`, `client.view.footing` | Who has just jumped again in the air; what the foot finds there: fire, a tendril, a charm, a ring of air |
| `client.view.fitting` | Measures the visible dressed mesh once at load time and resolves plate and knee positions from the pose |
| `client.view.solids` | Culls back faces and orders plates and tendril segments across bodies |
| `client.view.sweep` | Interpolates the path from hand to blade tip for a filled sweep |
| `client.view.impact` | What the picture does for the participants: shake, a closer or wider camera, speed lines, the black frame, the cut through the world. Never feeds the controls |
| `client.view.finish`, `finishstage` | The picture at the end of a great fight, on a stage of its own. Reads the world and changes nothing. Its stage: who stands where, the camera, the cut |
| `client.view.shadows`, `client.view.signs` | Who rises behind whoever stands still where there is no match; the ring behind somebody in the last seconds before a round |
| `client.view.painted` | Turns what is painted flat into a board that stands in the world: the wall of winners, the ring before a round |
| `client.view.carrying` | What somebody wears at the belt or pulls behind them, by the rows of `look_shapes`. Never on whoever is hidden |
| `client.view.clothing` | Clothes: meshes on the joints of the body, by the rows of `clothes`, and which parts of the body are not drawn under them. A body is cut into parts once, when it is loaded |
| `client.view.portrait` | The player's own body alone, for the windows of the character, of the spirits and of the forge, also with a look that is only tried on |
| `client.view.active` | One effect that is showing, and one wind-up |
| `client.view.fighter` | Prepared bodies and equipment, their positions and scene instances |
| `client.view.realms` | Balls in which the world is drawn in another style, from the rows of `art_styles`. The renderer decides for every pixel (`styles.glsl`, `realms.glsl`) |
| `client.view.crowd` | With many on a side: for whom an effect may fill the whole screen, by the rows of `crowds`, and one at a time |
| `client.view.presentation` | Applies events and prediction to the stage, sounds and HUD. Fills the camera, frame and overlay. Keeps the displayed view for picking |
| `client.view.spoken` | What a fight says in words and numbers: frames, banner, and what flies up from a blow |
| `client.view.presses` | Which words fly up, such as Immune: at most one for each press and enemy, none for a tick |
| `client.targeting` | Selection, tab order, focus, assist. The keys for the next enemy, and an attack without one, take only whom a spell would reach past walls and smoke (`space.isClear`); a target that one has is kept behind a wall. The focus lives only in the client; a cast names its own target, so none of this is a message. World clicks resolve one identity from the displayed view at button-down: whoever the rules let the camera see, or whom the picture shows past what `client.view.thinning` has opened. Release qualifies the click. Selection depends only on the supplied data |
| `client.camera` | Third-person camera, stopped by everything solid, also what one can see through. Not by what is small (`Triangle.small`, from the measures of the solid): that is drawn thin. At the last 5 yards nothing stops it but the level of the feet. How far away it is follows from the place, the angle and the chosen distance alone, never from how far its glide has come. A map whose outer wall is small needs its ground drawn 50 yards further |
| `client.view.thinning` | Which of the things that stand in a place are between the camera and the body it follows, or a creature that it fights, but never another player, and how thin they are drawn; and how far ahead of the camera nothing is drawn. What players have built is measured by the studio when it is forged, and is only cut before the camera and at the own back. Asks the drawn triangles, never the rules |
| `client.view.bulk` | How large the drawn things are, and whether a line meets their triangles |
| `client.platespread` | How much higher a plate goes to stand over its neighbours |
| `client.input.bindings` | Which key does which command. Rows give the commands and the keys at the start (`commands`, `bindings`); `local/keys.txt` has only the player's own changes. As in WoW the whole combination is looked up first, then with fewer of the held Shift, Ctrl and Alt |
| `client.spellbook`, `client.bars` | The book with the player's abilities on one page under headings, the light on those that belong together, the one that hangs on the pointer, and what the player put on the bar for each class (`local/bars.txt`). The server only hears which spell is used |
| `client.looks` | The rows that give the game's things a title, a picture and an importance |
| `client.control`, `client.controlmarks` | The most important aura or lock on somebody, shown large, how much shorter the next stun or root is, and the cooldowns of whoever shows them |
| `client.plates` | Plates over the heads, with casts. The bars are those of the frames |
| `client.pointers` | Arrows around the middle of the view to enemies outside the picture. They know what the plates know. Without a match only to the target. The white one to a point that is held and the blue one to a goal are drawn here too |
| `client.practice` | What the player did to a training post: counts blows in places without a match, and draws the panel under the target's frame |
| `client.recap`, `client.recapwindow` | What the player saw in the last ten seconds, and the window that says so at the end |
| `client.banner`, `client.ending` | Words across the screen, a word that must be obeyed only as wide as itself; the count before a match, and what is shown when after its end |
| `client.places` | Where the player keeps the large parts of the interface (`local/places.txt`). In a window without room they lie elsewhere, and come back when there is room |
| `client.interfacesize` | How large the player wants the interface, and what the window allows (`local/interface_size.txt`) |
| `client.score`, `client.pointbar` | The number of the round and who has won how many; under it a place to hold: both sides' percent, the bar, and when the player comes back. `client.view.heldplace` keeps it in the client's world and lays its circle on the ground |
| `client.choicecard` | One thing to choose, for any window: its picture, its title and a line under it |
| `client.talentwindow` | Rows of talents to choose from, and the reminder while an open row is undecided. The server decides; the wishes are only remembered for the next match |
| `client.macros`, `client.macrowindow` | What a line of a macro means, by WoW's rules for conditions, the player's macros (`local/macros.txt`) and the window where they are written. A macro does at once what several keys could do, and only one ability that shares the global cooldown |
| `client.menu` | The menu of Escape and the key screen. While it is open the key screen has the keyboard, so nothing is cast; releases still reach the game, so nobody keeps running |
| `client.play`, `client.clicking` | The first turns keys and clicks into commands, the second is what the mouse does with the interface. **The interface takes a click before the world does** and keeps that mouse button until it is released; while the mouse looks around, clicks belong to the world. Rows say what takes one (`clickable`) |
| `client.input.actions` | Turns a press into a command. A key ends what it began, even if it means something else by then. Clicks use the position on the button press even if focus arrives later. Studio keeps its own shortcuts |
| `client.seen` | One unit as this player last heard of it: auras, cast, control, talents, and cooldowns if its vow shows them |
| `client.models` | Fills the `uimodel` structs |
| `client.lighting` | Why a button lights up, and how much of its time is left |
| `client.partyframes` | Whom the small frames show |
| `client.hud` | What lies over the world, put together from its parts: `frames` (the player, the target, the focus, friends and enemies), `buttonbars`, `flyingnumbers`, `windows` and those below. `spot` says what a click can meet |
| `client.nametags`, `client.titles` | Names over heads where nobody fights, and how a title looks: plain letters, or strokes of gold with the sign of a vow. Also names across the screen before a round |
| `client.deedrows`, `client.deedviews` | The rows that name what one can earn in the forms of a mission, and the sentences about it; what the screen shows of the messages of `protocol/deeds.d` |
| `client.levelrows`, `client.levelviews`, `client.levelbar`, `client.advance` | Experience and levels: the sentences, what the screen shows of the messages of `protocol/levels.d`, the bar in the window of the character, and the strip after a fight with the new level |
| `client.seals`, `client.gains`, `client.winnerwall`, `client.showwindow` | The seals on the sheet at the gate; what a fight has given, said once; the wall with the first winners; the window where one chooses what others see |
| `client.windows` | The windows for what one does with others, which the HUD finds, presses, shows, draws and closes as one |
| `client.tooltips` | Checks the text rows at load and resolves the hovered button or aura into a `TooltipView` from read-only rules and state. `client.tipvalues` knows what each `{name}` in a text stands for |
| `client.otherframe`, `client.castbar` | The frame, cast bar and auras of somebody else. The target and the focus are the same struct |
| `client.errorlines` | Owns the HUD's one short-lived error and its fade |
| `client.tiptext` | The parts of a text that hold only while the unit's spell has a row, or only with an aura that changes it |
| `client.smallbuttons` | The small buttons in the corner. A press is `Menu.act`, the same that a row of the menu does |
| `client.auras`, `client.tooltipbox` | Arrange the icons and the bottom-right tooltip, lifting it above the bar and the small buttons on overlap. Hit test the final rectangles only with the pointer inside the focused window. Wrapping belongs to `ui` |
| `client.sounds`, `client.speaker` | `GameEvent` and moments of the animation to a list of sounds; plays that list through `audio` |
| `client.cache` | Names and other player-made data, asked for once |

`scene.effects` describes coloured vertices in world space. `render.effects` draws them after the world with depth testing,
before the interface. The renderer knows neither the source of the effect nor its lifetime.

### Studio practice

Studio's existing offline fight and script accept a configured area name and class
names. Reuse the online map, collision, appearance and bar loaders. WoW map names
still select the original client files and outfits. The opponent's mind belongs to
`game`, so that Studio, a server and later a boss use the same one: `game.partner`
chooses the enemy, `game.practice` decides what to press, `game.practiceways` reads
the ground and the spells. Where a place is held `game.pointways` sends it there first. A creature follows `game.encounter` instead: phases and moves from rows. Both are a `game.mind`, and `game.minds` alone says which one a class gets. `game` declares the rows, and whoever runs the fight loads
them and gives each mind its own seeded random numbers. A practice row supplies the
input policy. The rows of `practice_moves` say what
it presses, in order, and when. The moves with `inCombo` are one combo, `game.practicecombo`: when all of them are ready and paid for, the enemy is free and nothing that goes on hurting is on them, it does them one after the other in their order, on this one enemy, with nothing between. It keeps them, and what would go on hurting, back for that. It breaks the last one off when it has seen the enemy get loose. A slow is worth an escape from `slowPercent` on (30, ours), and only while it still has to reach its enemy or get away from them. A root always is. It knows the enemy's place and cast bar and its own
health `reactMs` late. It reads its own cast and ordinary admission
checks. Whoever starts the fight gives it a vow. Where it runs and hides is found from the map, never from coordinates. It cannot inspect pending human inputs,
private cooldowns or the combat random stream. It proposes ordinary commands to
the existing step. No separate fight resolution. The offline harness still lacks
the in-memory connection described in §3.2.

A Studio rematch discards the old notices and transient HUD feedback before
the first new command. Reuse the loaded widgets and their layout. The opponent
stays engaged if P was on and uses the next draw from its own stream.

### Threads

| Thread | Owns | Talks through |
|---|---|---|
| Main | Window, GL context, `game`, `ui`, `client` | |
| Network | Sockets, framing, encryption | Packet queues, both ways |
| Audio | Mixer state | Lock-free command queue; never allocates or locks |
| Workers | File reads, decompression, decoding | Job queue in, finished assets out |
| Crew | One shape each, while a place is loaded | The main thread works too, and waits until all are done |

One frame on the main thread: platform events, drain packets, zero or more fixed `game` steps, `client`
interpolation, `ui`, finish a bounded number of GPU uploads, `render`, swap.

### Enforcement

1. **dub.** Each `dub.json` lists exactly its row above. Importing a higher layer then fails to compile.
2. **Names.** Every D module is called `engine.<module>...`, for example `engine.core.bytes` in `core/source/engine/core/`, because the D runtime
   already owns `core.bitop`, `core.time` and others. Names in this file leave `engine.` out. dub packages are `engine-core` and so on.
3. **An import check.** dub also exposes the dependencies of dependencies, so `render` could import
   `platform` unnoticed through `gpu`. A small tool, `tools/checkdeps`, must read the table above, scan
   `import` lines and fail on anything not listed. Run it with the tests. It also compares each
   `dub.json` with the table and enforces P1 and the import part of G5.
4. **One command.** `tools/check.sh` runs the import check, every test and a release build of each module, all modules at once.
5. **The server build.** It links no GL, X11 or audio library. If it needs one, a layer has leaked.

## 3. Data contracts

Two rules cover both files and packets:

- **Bytes are untrusted.** Decoding checks every length, count, index and enum before using it, and throws
  `WireException`. Only the boundary catches it: the asset loader marks the asset failed, a session disconnects.
- **Decoding is pure.** Bytes in, a value out, no file, socket, GL or global access. So every decoder is
  testable and runs on any thread.

Shared by both, in `core.bytes`, little-endian and bounds-checked:

```d
struct ByteReader          // over const(ubyte)[]
{
    const(ubyte)[] take(size_t n);   // throws WireException when short
    T get(T)();
    bool empty() const;
}
struct ByteWriter { void put(T)(T value); void raw(scope const(ubyte)[] bytes); }
```

### 3.1 Files

Data passes through these stages, and each knows only its neighbour:

```
source file ─► formats.import ─► Asset struct ─► Format.encode ─► pack       (cook, offline)
pack ─► FileSource.read ─► Format.decode ─► Asset struct ─► render upload    (game)
```

**Where bytes come from.** Directory (development), pack (shipped) and memory (tests) implement this. An MPQ
reader can too, in `formats`, for use by `cook`.

```d
interface FileSource
{
    bool has(scope const(char)[] path);
    immutable(ubyte)[] read(scope const(char)[] path);
}
```

Paths are lower case, `/`-separated, relative and without `..`. Sources are stacked, and the last one mounted
wins, like WoW's patch archives.

**What a format is.** Any type that satisfies this, checked at compile time:

```d
struct FormatId { char[4] magic; ushort version_; }

enum isAssetFormat(F) =
    is(F.Asset == struct)
    && is(typeof(F.id) : const FormatId)
    && is(typeof((ref ByteReader r) pure @safe => F.decode(r)) : F.Asset function(ref ByteReader) pure @safe)
    && is(typeof((ref ByteWriter w, const ref F.Asset a) pure @safe { F.encode(w, a); }));
```

```d
struct MeshFormat
{
    alias Asset = MeshData;                 // plain arrays, no GL names
    enum id = FormatId("EMSH", 1);
    enum maxVertices = 65_535, maxIndices = 1_000_000;

    static MeshData decode(ref ByteReader r) pure @safe;
    static void encode(ref ByteWriter w, const ref MeshData m) pure @safe;
}
static assert(isAssetFormat!MeshFormat);
```

The loader, not each format, reads the common header: magic, version, payload length, checksum. A version
mismatch means "cook again"; the game carries no upgrade code.

**How it is requested.** Never blocking, always by handle:

```d
struct Handle(T) { uint index; uint generation; }
enum LoadState { empty, queued, ready, failed }

// AssetStore
Handle!(F.Asset) request(F)(AssetId id, Priority priority) if (isAssetFormat!F);
LoadState state(T)(Handle!T handle);
const(T)* peek(T)(Handle!T handle);         // null unless ready; valid for this frame
```

`AssetId` is a 64-bit hash of the path, in `core`, so `scene` can name assets without knowing the store.
`cook` rejects collisions. `render` draws a placeholder for whatever is not ready or has failed.

**Which data.** `assets.content` is the one loader of tables for every program, and the only code that knows folders of `data`. A row of `data/content_sets.txt` names the
folders that belong together, in order. A folder in `adds` contributes only new row names. Other later files change existing
rows, except that the last folder replaces the tables listed in `whole`. A mode, map or look
of its own is therefore a folder and a row, not a branch: nothing can ask a `Content` which set it is. Until there are packs, a set brings loose files that were
converted offline: meshes by `apps/cook/import_scene.py` from glTF, pictures as RGBA, sounds as WAV, fonts as they are.

**Bodies share their clips.** In the recipe (`data/free/import.json`) a mesh has `clips` of its own, or names in `clipsOf` the output of an earlier entry that has: both must have the same joints in the same order,
with the same parents and the same rest pose. The importer refuses anything else and says which joint differs. The cooked mesh then holds that file name and no clip. `assets.cooked.Meshes` finds the clips when it loads: it reads each file
once and gives every body the same clips in memory, so they are stored once and loaded once. It checks parents and pivots again, because files are untrusted. Clips are never passed on: the mesh that is named must have its own.

**Data tables.** The record type is the schema. `game` declares it. People write rows as text in `data/`, where they name each other, and
`core.tabletext` reads them for tests and for `cook`. `assets` generates the reader for the cooked form:

```d
@Table("cooldown_categories") struct CooldownCategoryDef
{
    @Key uint id;
    @MaxLength(64) string name;
}

@Table("spells") struct SpellDef            // shortened; see GAMEPLAY.md
{
    @Key SpellId id;
    @Ref!TextDef TextId name;
    Power power;
    uint cost, castMs, cooldownMs;
    @Optional @Ref!CooldownCategoryDef uint category;   // cook checks that the row exists, unless 0
}
```

A field can be a **tagged union**: one of several structs, each with named fields, as creature rules, conditions and objectives need. `cook`
rejects a row that fills in the wrong one. Text for players lives in one `texts` table by id and language, never in other records.

Every change to a record changes its layout hash, stored in the cooked table, so old data is refused.

**Maps.** `maps` gives each map the number that `EnterArea` carries. `Content.at(map)` puts the folder `maps/<name>` first, so a map brings its own solids, waters, markers, daylight, things and what drifts in its wind.
In `studio` the `Atlas` turns a number into collision and scenery. Scenery is a model from a file, or a **thing**: rows of `things` say where it stands, rows of `thing_pieces` of which simple shapes it is made. For a map on which players build, the `Workshop` makes all 60 shapes once, paints them in the colours of the mood through one palette picture, and all pieces of a kind are drawn in one go.
`studio.raising` builds the shapes of a place on several threads and then gives them to the renderer one by one. `thing_pieces` is the same for every map and read once. A shape grows in the `Pile`s of its thread, which are used again for the next piece.
What one can walk into is only `map_solids`, and a test holds the two together.
A piece with `brush`, `crook` or `chip` is worked over by `studio.handmade`. Of a thing, which has no skeleton, `Vertex.uv` then says in yards where strokes lie, and `Vertex.bones` how strong strokes, moss, soot and bare wood are.
However many colours a thing has, what does not glow is one part and what glows another (`studio.colours`): its picture holds one point for each colour, and the last of `Vertex.weights` says which, 254 the first. 255 means that `Vertex.uv` says it, as in the colours of a mood.
`render.plan` draws what is wholly solid the nearest first, so that nothing is painted that is then hidden.
A `blossom` is a clump of cards (`studio.foliage`): `Renderer.add` is told from how far on it may leave some of them out, and `Vertex.weights` says which way each corner lies from the middle of its card, and `Vertex.bones` its colour. What may be in the way of the camera is asked for the plain shapes.
Pieces of the kinds `moss`, `soot`, `bare` and `hollow` are no shapes: they wear the others of their thing.

**Lamps.** `Sky` carries the lamps of a place, and `render` lights with the 32 nearest to whomever the camera follows (`Frame.follows`, yards ahead of it), softly less until their reach ends. Fog begins behind them too. Models without a skeleton keep the averaged normal of a corner in `Vertex.weights`, so that
the ink line around a box stays closed.

**Importers** turn foreign bytes into our `Asset` structs and stop there. Until we have our own art, WoW's files stand in: `cook` reads them from the
developer's own 3.3.5a client, at a path in a local setting, and writes loose cooked files to a folder **outside the repository**. They are never
committed, packed or distributed, and the game must run when every one of them has been replaced. The formats are in
[audit 9](docs/audit/audit-9-rendering.md).

### 3.2 Packets

**A message is a plain struct.** Its direction and opcode are attributes; the serializer is generated from the
fields in declaration order. Nobody writes `put` and `get` calls for a message.

```d
enum Opcode : ushort { hello = 1, refused = 2, castSpell = 8, spawnUnit = 14 }     // all of them: audit 8, section 4.5

@ToServer(Opcode.hello)       struct Hello       { ulong protocol; uint build; @MaxLength(256) ubyte[] ticket; }
@ToServer(Opcode.castSpell)   struct CastSpell   { uint request; uint spell; ushort target; uint tick; uint stopInput; }
@ToClient(Opcode.spawnUnit)   struct SpawnUnit
{
    uint tick;
    ushort unit;
    @MaxLength(24) string name;
    @MaxLength(64) AuraState[] auras;      // and more
}

alias Messages = AliasSeq!(Hello, Refused, CastSpell, SpawnUnit);

void encode(T)(ref ByteWriter writer, const ref T message);
T decode(T)(const(ubyte)[] body_);          // the whole body or an exception
```

| Rule | Enforced by |
|---|---|
| A string or array has `@MaxLength` | Does not compile without it |
| Its length is checked before allocating | Generated decoder |
| Leftover bytes are an error | `decode` |
| Strings are valid UTF-8 | `decode` |
| Floats from a client are finite and in range; ids exist; the action is allowed | `server`, before `game` sees them |
| Both ends agree on the format | `protocolHash`, below |

`protocolHash` is computed at compile time from every message's name, opcode, field names, types and limits, one hash for each kind of
connection. No version number to forget. **Frozen forever:** opcode 1 is `Hello` and its first 8 bytes are the hash, opcode 2 is `Refused`. The
server reads the hash before it decodes the rest, so even a client with another `Hello` is told "update your client".
`build` is the number of the rows that both sides must have alike (`server.sharedrows`, and the solid map of every place). Another number gets the same
answer, before anybody is told anything.

Further rules, from [audit 8](docs/audit/audit-8-connection.md), which lists the 29 messages:

- The message declares its channel, the session state it is allowed in, its highest rate and its largest size. The call site chooses nothing.
- Everything the server says about the world carries its tick. The two channels are not ordered against each other.
- A command that does something each time it arrives has a request number. The answer repeats it, and a repeated number is answered again, not performed
  again. A command that only sets a state (target, attack) has none, since repeating it changes nothing.
- Nested structs and arrays are allowed, unions are not. A count is one byte when the limit is at most 255, else two.
- The largest size of a message is computed from its fields and limits. An unreliable one above 1,148 bytes, or a `Hello` above 510, does not compile.
- On the single ordered connection, the client replies to each `EnterArea` with `AreaReady` carrying the match id before sending commands.
  The server ignores area commands until that reply. A future separate channel would need its own way of identifying the match.
- Owner movement inputs identify jump presses within this connection and match. `JumpResult` is reliable, while
  `Snapshot` carries a result serial and an input finality boundary on every part. Never infer takeoff from `lastInput`.
  Independent datagrams would need a session generation on movement and results before they could cross area boundaries.
- Unit ids on the wire are given out by the area and say nothing about the account, the character or the node.
  They are 16 bits: the unit's place in the area. In `game` a `UnitId` also says which of the units that have had the place it is, its *life*, and
  `World.exists` is true for that one only. `World.at` turns a number from a client into the id of whoever has the place now, or nobody.

**Transport** moves opaque frames and never looks inside:

```d
enum Channel : ubyte { reliable, unreliable }
enum LinkState { connecting, open, closed }
struct Packet { ushort op; immutable(ubyte)[] body_; }

interface Connection
{
    void send(Channel channel, ushort op, scope const(ubyte)[] body_);      // queues a frame with the message's channel
    void flush();                          // writes queued frames as far as the transport takes them
    bool receive(out Packet packet);        // false when empty, also advances pending writes
    LinkState state() const;                // polled; there are no callbacks upwards
    LinkStatistics statistics() const;
    void close();                          // tries pending writes, then closes
}

interface ServerConnection : Connection     // what a listener gives out, and the server's end of an in-memory pair
{
    void accept();                          // from now on this client may send frames of any size
}
```

On a stream a frame is `ushort length, ushort op, body`; length counts op and body. What a server receives from a client
is at most 512 until it calls `accept`, which it does just before it sends `Welcome`. A client has no such limit for what it receives, because it has checked whose
server it is. A datagram is `ushort op, body`, at most 1,150 bytes.

A caller can queue a tick's frames with `send` and write them together with `flush`. Both channels share that batch on TCP. `flush` does no socket reads and
returns when the socket would block. `receive` continues pending writes while polling for packets. An explicit `close` makes a final non-blocking write attempt,
and frames already given to the transport remain available to the peer. On failure the connection closes immediately. See [audit 8](docs/audit/audit-8-connection.md),
section 6.4.

**Encryption.** TLS 1.3 over TCP with OpenSSL (tested with 3.0.13), for `auth` and for the gate, both channels in one connection, with the delay algorithm off. WoW,
Guild Wars 2 and Final Fantasy XIV use TCP too. The price is known: one lost packet delays everything behind it, and at 100 ms ping with 1% loss an enemy is then
shown to jump up to 3.4 yards ([audit 14](docs/audit/audit-14-prediction.md)). If testers suffer from it, `unreliable` moves to QUIC or DTLS behind the same
interface. No cryptography of our own, and no plain text mode, also not in development.

An in-memory pair implements `Connection` for tests and for solo play, so solo and multiplayer run the same path.

**Dispatch** is one generated `switch` per side, in `client` and in `server`:

```d
@Handles(State.inWorld) void onCast(in CastSpell message) { ... }
```

Two handlers for one message, or a message for the side with none, must be compile errors. A message in the
wrong session state is refused before decoding.

### 3.3 UI scripts

**The toolkit is WoW's model, cleaned** ([audit 10](docs/audit/audit-10-interface.md), sections 18 and 20). What it has to have:

| Part | Rule |
|---|---|
| Draw order | WoW's nine strata, levels and five layers; inside a layer the order of creation. Batching never reorders |
| Layout | WoW's nine anchor points, to the parent or a sibling, several at once. Solved once a frame at a fixed place. A loop is an error that names both widgets |
| Copies | A screen can be made several times, inside another and at another scale, text included: the focus is the target's screen at 0.75 |
| Size | A virtual screen 768 high, times WoW's automatic scale and the player's own size in hundredths (`client.interfacesize`). Whoever counts in units asks `Ui.unit`, and keeps no pixels from one picture to the next. Borders and text snap to pixels |
| Input | One focus object. The game's bindings listen last. Lost focus releases every held key. **Spells cast on the press**; release is a setting |
| Text | Named styles, text ids from the first day, colours by meaning (`hostile`, `mana`) so that a player can change them. A free font |
| Glyphs | `platform` rasterises them, `scene` owns the metrics, `render` the atlas |
| Templates | A Lua function or table with named parts. No global names |

The owner's reliable `Cooldowns` updates include stored uses and time to the next use. A use or timer
change alone is enough for an update. The client uses the same cast-time modifiers and readiness rules
as the server. An authoritative start or launch supersedes a wrong prediction in either direction.

Cooldown sweeps and nameplates know the game, so they belong in `client`, built on `ui`.

Screens are written in Lua; widgets, layout and drawing stay in D. Lua tables also describe the layout, so there
is one language and no XML parser. `client` loads the script text through `assets` and hands it to `uiscript`.

```lua
local bar = ui.StatusBar { width = 200, height = 12, anchor = { "bottom", 0, 40 } }

ui.on("player.health", function(player)
    bar:setRange(0, player.maxHealth)
    bar:setValue(player.health)
end)

ui.Button { text = "Cast", onClick = function() ui.request("cast", { slot = 1 }) end }
```

Scripts touch the program in exactly these ways, all declared in D and bound by generated code:

| Contract | Direction | Form |
|---|---|---|
| View model | `client` → script | A D struct, copied to a read-only Lua table |
| Event | `client` → script | A name with one view model type; an unknown name is an error |
| Keyed view | `client` → script | The same struct for any unit: `ui.watch("unit.health", "party2", fn)`. Only what is watched is sent, once a frame |
| Query | script → `client` → script | A question with arguments, such as one item's tooltip. The answer is pending, ready or failed |
| Action | script → `client` | A name with one argument struct, validated like a packet, then queued. It always ends in "accepted" or a typed error |
| Live widget | D | Cast bars, cooldown sweeps, nameplates and floating numbers move in D. A script binds one to a unit or a time span, and styles it |
| Condition | script → D | Text such as `"combat and not mounted"`, parsed when set and evaluated in D. Also used by macros. A mistake is refused, never true |

- **Sandbox.** No `io`, `os`, `debug`, `package` or bytecode loading. Each state has a memory limit, and each call
  an instruction limit.
- **Errors.** Every call into Lua is protected. A failing handler is logged with its traceback and switched off; the
  rest of the UI continues.
- **Boundary.** A D exception must not unwind through Lua's C frames, and a Lua error must not jump over D frames
  that need cleanup. The generated wrapper catches the D exception, leaves its scopes, and only then raises in Lua.
- **Lifetime.** Lua holds generational widget handles, never D pointers. Using a destroyed widget is a Lua error.
- **Reload.** Scripts reload while the game runs: destroy the state and its widgets, run again, resend view models.

**Protected actions.** Each action struct declares who may request it, from the first one on:

| Attribute | Meaning | Examples |
|---|---|---|
| `@TrustedOnly` | Our own scripts only | Movement, casting directly |
| `@Needs(Gesture)` | Only during a real key press or click | Trade, joining a queue, buying |
| `@Needs(OutOfCombat)` | Not during combat | Changing bars, key bindings, macros |

Scripts are ours for now. Addons would each get their own Lua state, so they cannot disturb ours. To cast, an addon sets up a `SecureButton` out of
combat, and D performs the action on the press. This limits automation by addons; it is no defence against a modified client.

### 3.4 Tests every contract needs

- Round trip: `decode(encode(x)) == x`.
- Every truncated prefix throws `WireException`, and so does one extra byte.
- Counts over the limit throw before allocating.
- Random bytes never crash, hang or exceed the memory limit.

## 4. Prohibited patterns

"Seen in" names the place in the reference that shows the cost.

### Game logic

| # | Prohibited | Instead | Seen in |
|---|---|---|---|
| G1 | Reading files, packs or MPQs | Receive typed tables and collision data as arguments | `DB/Rec/MapRec.cpp` |
| G2 | Drawing, or importing `gpu`, `render` or `scene` | Expose state; `client` builds the frame | `UnitMissileTrajectory_C.cpp:575` |
| G3 | Calling the UI or playing sounds | Append a `GameEvent` | `Object` → `Ui`, 155 includes |
| G4 | Sending or parsing packets | Take intents, return results | `Object`, about 140 sends |
| G5 | Wall clock, global random state, or iteration over an unordered table | Tick number, seeded generator, ordered containers | |
| G6 | Frame time in rules | Fixed step only | |
| G7 | Code for one spell, class, creature or map | Data, as [GAMEPLAY.md](GAMEPLAY.md) describes; its section 8 has the full list | |
| G8 | A function that calculates a result and also applies it | `resolve`, then `apply` | Emulators: shields are used up while damage is calculated |

### Network

| # | Prohibited | Instead | Seen in |
|---|---|---|---|
| N1 | Any rendering, UI or entity logic in `net` or `protocol` | Queue packets; `client` interprets them | `NetClient.h`, `NetClient.cpp:414` |
| N2 | Hand-written field-by-field packets outside `protocol` | Message structs | `Ui/CalendarEvent.cpp:547` |
| N3 | Handlers registered at run time from anywhere | One generated dispatcher per side | 210 registrations in `Ui` |
| N4 | Touching game state from the network thread | Drain the queue on the main thread | |
| N5 | Trusting a count, id, position or result from a client | Validate, then let `game` decide | |

### Renderer and GPU

| # | Prohibited | Instead | Seen in |
|---|---|---|---|
| R1 | GL calls or GL names outside `gpu` | `gpu` types | 137 `Gx` calls in `Ui` |
| R2 | `render` asking `game` for anything | Everything it needs is in `scene.Frame` | `WorldClient` → `Object`, 20 includes |
| R3 | Changing game state while drawing | Rendering reads a `const` frame | |
| R4 | State left set for the next draw to inherit | Complete pipeline state with each draw | `GxRsSet` sequences |
| R5 | File reads or decoding during a frame | Request early; draw a placeholder | |

### UI

| # | Prohibited | Instead | Seen in |
|---|---|---|---|
| U1 | Reading entities directly | View models filled by `client` | `Ui` → `Object`, 470 includes |
| U2 | Sending packets | Request an action | about 270 sends in `Ui` |
| U3 | Opening files | Name an `AssetId` | `Ui/MinimapFrame.cpp:972` |
| U4 | Deciding rules, such as whether a cast is allowed | Show what the view model says | |
| U5 | Engine widgets that know a game screen | Game screens are Lua scripts | `Frame/CSimpleColorSelect.cpp:27` |

### UI scripts

| # | Prohibited | Instead |
|---|---|---|
| S1 | Lua outside `script` and `uiscript`, above all in `game` or `server` | D code and data tables |
| S2 | Hand-written bindings using the Lua stack | Generated from D signatures and structs |
| S3 | Giving scripts entities, packets, files or D pointers | View models, actions, `AssetId`s, handles |
| S4 | Polling state in a per-frame script handler | React to events; animate with D animations |
| S5 | Trusting an action because our own script sent it | `client` validates it, and the server decides |

### Assets and data

| # | Prohibited | Instead | Seen in |
|---|---|---|---|
| A1 | Casting file bytes to a struct pointer, or patching offsets in place | Decode into a new value | `MapObjRead.cpp:58`, `M2Shared.cpp:135` |
| A2 | Using a size or offset from a file unchecked | `ByteReader` and explicit limits | `MapObjRead.cpp:58` |
| A3 | Third-party formats in the shipped game | Import in `cook` | |
| A4 | A record type that reads itself | Generated table reader | `DB/Rec/*.cpp` |
| A5 | Retrying or aborting the program on a missing asset | `LoadState.failed`, a placeholder and one log line | `CMap::SafeOpen`, `Map.cpp:2454` |

### Platform and code in general

| # | Prohibited | Instead |
|---|---|---|
| P1 | `version (Windows)` or `version (linux)` outside `platform` | Add a service to `platform` |
| P2 | OS types (`HWND`, `Display*`, `snd_pcm_t*`) in a public signature | Opaque structs |
| P3 | Locks, allocation, the GC or logging on the audio thread | `nothrow @nogc` and the command queue |
| P4 | Mutable module-level variables as shared state | Pass it in; `apps` creates it |
| P5 | An "engine", "context" or "manager" object that reaches everything | Pass the two or three things needed |
| P6 | `@trusted` on a whole function body | Wrap the one unsafe call and say why it is safe |
| P7 | GC allocation per frame in hot paths | Reused buffers or a per-frame arena |
| P8 | A value whose size is not a multiple of 8, such as `Vec3`, at the end of what is alone on the heap: the value of an associative array, a class, a `new` struct, or the elements of an `Appender` or of `filter(...).array` | dmd 2.114 reads up to 7 bytes behind it when it is passed by value, and at the end of the heap that ends the program. Put another field last, or `align(8)` before the struct. Arrays from `new`, `~=`, `dup` and `map(...).array` have room behind them |

An exception to any rule needs a line in this file saying where, why and when it ends.

## 5. Build order

Each step runs on both systems before the next begins.

1. `core`, `platform`, `tools/checkdeps`: a window, a cleared screen, a tone, an echoed socket.
2. `game`: the first slice in [GAMEPLAY.md](GAMEPLAY.md), headless: spells, auras, stats and procs from tables, two classes, 3v3 and 3v5 in the `elimination` mode,
   and movement over a collision map built in the tests, with the client's prediction tested under delay and loss.
   `game` imports only `core`, so the tests pass in tables held in memory.
3. `gpu`, `scene`, `render`: a smooth, lit mesh from memory, with one sun and soft shadows.
4. `assets`, `formats`, `cook`: WoW's human male and Nagrand Arena, imported, cooked and loaded without blocking.
5. Skeletal animation: skeletons and clips in `formats` and `assets`, poses and blending in `client`, skinning in `render`.
   The body idles, walks, runs and turns without sliding feet, and strikes with the upper body while the legs run.
6. `client`: humans moving through Nagrand Arena at a fixed step, fighting with the rules from step 2.
7. `protocol`, `net`, `server`: solo play through the in-memory connection, then over a socket.
8. `ui`, `audio`: targeting, action bar, health and cast bars, nameplates and damage numbers. Widgets in D, screens described as data from the start,
   so that step 9 adds handlers and remakes nothing. Sounds from `GameEvent`s.
   **Stop here until the fight is fun.**
9. `script`, `uimodel`, `uiscript`: handlers in Lua for the same screens, with live reload. The moving parts stay D widgets. Then every new screen is a script.
10. Final characters, places and effects, only once the checks at the end of [LOOK.md](LOOK.md) hold.

## 6. Decisions

| Question | Decision | Reason |
|---|---|---|
| Run WoW's interface files? | No. We copy its widget model and names ([audit 10](docs/audit/audit-10-interface.md)) | They need 1,739 engine functions and Lua 5.1, break rules here and cannot be shipped |
| Does the shipped game read MPQ? | No; only `cook` may | Our own pack is simpler, and no foreign format constrains the engine |
| Is the UI scripted? | Yes, in Lua 5.4, with layout as Lua tables | Screens change without a rebuild, and Lua is small, portable C |
| Which GL version? | 4.5 core | Direct state access suits rule R4; also debug output, compute and persistent buffers. Costs GPUs from before about 2012 |
| Player addons? | Not yet | The contracts in 3.3 allow for them; opening them waits until the game works |

### Grounded travel inside game

- game.travel owns the fixed horizontal velocity and distance budget carried by Body. Only
  movement.stepBody advances it. The launch check uses the same calculation on a copy.
- game.sweep follows supporting geometry and sweeps the existing capsule. game.collision
  supplies its existing spatial index, distances and support tests. Ordinary walk is unchanged.
- Rule rows distinguish a selected direction reference from an effect recipient. A self
  displacement runs at launch. Presentation, server transport and Studio do no path planning.

client.predict.moving owns speculative travel and the single physical replay. The existing
jump evidence owns disputes. server.snapshots writes the travel boundaries and continuation
state. Remote travel uses client.view.track with exact server times and no extrapolation
of a high-speed segment. No extra physics in Studio.

The owner uses reliable end evidence to stop a matching path before the next
input. Only a full owner snapshot anchors physical position and acknowledgements.
Keep the end with local replay in client.predict.moving, including its request
association. client.predict.snapshots separates the public and owner boundaries.

A directional displacement uses one movement key outside the bar. Rules.directionalSpell
finds at most one such spell per class from its learned effects. Controls exposes the
press directions without sampling movement. UseSpell and a queued Cast retain that
input by value. game.travel.resolveTravel gets velocity and distance from the input or
enemy. displace passes both to beginTravel. Only stepBody advances a path. A disputed
position can withhold local travel prediction without withholding a valid request.

For a local facing refusal only, client.predict.feedback can check the same
visible enemy's newer travelling position against the physical owner. Permit
uncertain submission only if the owner faces that position and it remains
in range. Never replace the interpolated target in MatchView or predict a
cast on this evidence.

### Travel boundaries at replacement

Keep each committed start in Unit.travelStarts until the next step. Capture
Unit.movingSerial at movement entry. These are execution facts, never inferred
from the serial at the end of the step. The server sends transitions in order,
using each launch's own position, serial and request. No new packets or input rules.

### Position uncertainty after an accepted move

For a target-dependent press while a confirmed unpredicted owner move is ahead
of the accepted body, submit the uncertain range test once. Do not start a local
cast or pay for it. A ranged displacement can also disagree at its near limit
while an enemy is crossing that boundary on Track. Require evidence from that
same currently visible mover. Preserve ordinary target, refusal and server rules.

### Forced movement in game

- game.effects uses the contact result of game.damage.apply. A validated damage row
  can also supply direction awayFromCaster, distance and speed. It stays on the hit path.
- game.force checks and settles one pending force per Unit. game.cast_ revalidates
  competing queued self movement before launch. The simulation owns the order.
- game.sweep reports the attained endpoint, reach and closing wall contact.
  Geometry never receives the cause of motion. game.travel and game.movement
  decide when to end travel, including after landing.
- Body.travel carries the forced origin. game.movement.stepBody advances it on the
  same path for simulation and replay. game.sweep queries first contact against the
  existing capsule and triangles. In forced flight Body.velocity retains ordinary air
  momentum, Travel.velocity supplies horizontal displacement. No extra jump.
- Do not use a zero
  request to infer forced origin on the network.

### Movement after contact

The game records each committed path and the serial that entered movement on this
step. Trial bodies record nothing. server.snapshots consumes those starts with the
previous and final path. Self extraction is shared by Snapshot and ForcedOwner.
client.predict.snapshots accepts the freshest owner report separately from the
snapshot acknowledgement. Both use the same jump-aware client.predict.moving
replay and game.control.predict. Public positions stay on view.track. Only the
origin tag of an interval affects stride. No second clock or solver.

## Secondary power from damage

The optional class rule in power_gains selects a distinct fixed pool. Game owns
earning, thresholds and affordability. The area projects the same pool for each
recipient. SpawnUnit and Vitals append one byte named secondary. Reconstruct the
selected pool on entry and update alongside the primary without predicting hits.
Only actual aura state represents a transformation. No movement snapshot changes.

PowerKind also names strain (next wire id 4) so the exhaustive game-to-wire
translation still holds. Existing primary tags and their values stay intact.

AuraState and AuraChanged also carry tickDamage, the whole outgoing periodic
snapshot before defences. Four reliable bytes per aura raise the largest
SpawnUnit body to 1,384 bytes. Re-entry and ordinary updates use the same value.

Both then carry `slow`, one byte: how much the aura slows now, in percent, 0 for not at all. The server alone
knows it: talents and passives of the caster change it, and something can take it out of a mark. SpawnUnit grows by 64 bytes at most, to 1,448.
