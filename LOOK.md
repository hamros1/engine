# The look

**Straight out of anime, taken to the extreme** (the user, 22 December 2026, about the black and white impact frame: "This is how things should look. Everything."). Choose the bold version and tune down after they have looked.
**Slightly less cartoonish** (the user, 24 December 2026, after seeing it): thinner lines, soft light, worn stone, quieter colours, straight bars and buttons. Darker and more grown-up anime, not realism, and the great moments stay as they are. Numbers, the pictures beside the body, small icons, windows and the effects of ordinary buttons followed on the same day (below).
This replaces the plain grey world for the set `free`. The shapes are still stand-ins; the drawing is ours:

- **From light to shadow without an edge.** Shadows are blue-violet, never grey. A body has a soft bright edge towards the sun. Colours of bodies and places are a fifth quieter than in their files.
- **Worn.** Stone, wood and ground have stains, large and small, made by `light.glsl` from the place on the thing, and on the ground from the place in the world. Bodies have none.
- **By hand** (approved on 25 December 2026 for all of Tomoshibi, first built at the gate of the shrine): strokes of the brush along each piece instead of stains, moss, soot and bare wood where they have a reason, hollow steps, beams a little crooked,
  and no two alike side by side (`studio.handmade`, `hand.glsl`). Its scripts in `apps/cook/scenery` write the rows. Strokes lie on the thing and fade before they are narrower than two pixels, so nothing shimmers. What has strokes and is at most 0.06 yards thick is paint on the ground, a trodden way or fallen petals, and has no ink. Grass, small flowers and fallen leaves are pieces of the ground itself (`green.py`): along walls, trees, stones and the edge of a way, lower than half a yard, and never where one walks or fights. Moss and soot end softly, strokes with an edge. Where one walks and what one runs into stays as it was. Why: [audit 30](docs/audit/audit-30-handmade-look.md).
- **Crowns** (`studio.foliage`): cards with dabs of the brush, lit as soft balls, dark below and inside and with a light edge towards the moon. A tree has at most 4,000 triangles, and all crowns share one picture of dabs, which the corners colour. Beyond 22 yards fewer and larger cards are drawn, down to a third. No ink on them. Their light is worked out at the corners, not in each pixel: cards lie over each other many times.
- **Ink.** Thin black outlines, `ink` pixels wide in a picture 900 high, thinner far away and about half as wide on places. It is the same model a little larger, seen from inside. Far away the ink of a body sinks up to 0.14 yards behind it, so that only the outline of the whole stays and not that of each lock of hair.
- **Hidden** (`veiled`): of your own hidden body only the dots of a printed screen tone are left, a third of it. An enemy who does not see you gets nothing drawn.
- **Thin** (`Instance.thin`, `client.view.thinning`): whatever stands between the camera and your own body, or a creature (`creatures`) that you fight within 40 yards, target or not, keeps only 15 of 100 parts of its surface, in the same dots, and its line with it. What stands over the middle of the picture does so too, unless a player whom you can see is behind it. **Another player never opens anything,** friend or enemy, target or not, and whether a person or the computer plays them: against players a pillar hides. What fills the picture before your own body loses the dots too: from a quarter of its size by its distance on, wholly at 0.4. **Before a creature dots always stay,** and of everything the foot, as far as it is lower than half a yard over your feet: so one sees what blocks. It comes and goes in 0.2 seconds. What is wider than 16 yards both ways is ground: a ledge, a terrace, a slope. Of it only that gives way which is behind your own back when the camera stands in it, so nobody is seen through the rest; and what players have built does the same. So a thing that is to give way must not share a thing with the ground under it. **Your own body is always seen:** nothing brings the camera nearer than 5 yards, no wall, house, ledge or stair; it goes into them and they give way. Only looking up it comes nearer, as on level ground, and never under your feet. The user decided on 25 December 2026 that the camera stays 5 yards behind you when there is a wall at your back; that ledges, terraces and stairs follow the same rule is our reading of it. **Different from WoW**, where the camera goes on to the head and the body fades until you see with its eyes. **What you see you can click,** also past what is only dots or not drawn, and nobody whom a pillar or a wall hides.
- **Close before the camera** (`Instance.givesWay`, `Frame.clear`) nothing is drawn of what is no ground, as far as it is higher than half a yard over your feet: 42 of 100 parts of the way to you, 9 yards at most. The foot of a wall stays. What is cut open has no lines, since they are the inside of a black shell. `test/outlook.d` measures on every map, from every marker and at 9, 20, 32 and 50 yards, how much is covered. This is so whoever stands behind it, but it shows nobody whom one could not see from the same place by looking around (`test/hiding.d`).
- **Left behind** (`echo`): a ghost, a feint, or whoever moves faster than the eye leaves its own body there in the pose it had, all in one colour with a light line. It goes as dots of a screen tone that shrink. Ours, after the afterimages of anime.
- **Sky.** A burning evening, a huge sun low over the wall, and soft clouds.
- **Night,** for places that say so (`night` in `daylight`): a huge moon instead of the sun, hard stars, and lamps whose light grows softly less until their reach ends. Never a haze.
- **In the wind** (`drift`, a table that a place may have): petals in the village, embers over the arena. Flat pieces of two halves, few enough not to hide a fight, and none within 1.5 yards of the camera. They fly around whomever the camera follows, however far away it is.
- **Words of people** in a paper bubble with a thick black edge, a tail towards the speaker and the name on red paper (`client.talkwindow`). It hangs beside them, on the side away from the middle, so that one sees whoever speaks, oneself and the way ahead. Where that side has little room, as in 4:3, it becomes narrower, down to 240 units (ours). Only where there is no room at all does it hang over their head. What one can answer stands under them, one line each. Words that nobody asked for come in a small bubble and in the chat, so that they cover no fight. A red brush mark over a name: that one has a mission for you, pale when you have done it before. Names over heads in the same letters.
- **The sheet at a gate** (`client.papermap`): old paper with hills, water, a red dashed road and a seal, all drawn by code. It lies at the left of the middle, so that one goes on seeing the gate. **What is to be done** stands at the upper right with the rank as a stamp (`client.goalstrip`). The bubble of whoever speaks is as high as the words need.
- **Whom an enemy is after:** a red eye with three lashes opens over that one's head (`client.hunted`), with their name and the same eye under the bar of a boss. Only with two or more on a side. On the sheet somebody who is wanted is a black mask with horns.
- **The empty shrine** is the village turned over: the same gate broken, the same lanterns without a flame, a red moon and ash instead of petals. A red circle in its floor shows where Narai comes.
- **What players say** hangs over them in a smaller bubble of the same paper; a yell has a red edge with teeth (`client.chat.bubbles`). The chat itself is plain letters at the left, in WoW's colours, with no panel behind them until one writes.
- **What somebody asks** (`client.questionstrip`) lies on torn paper at the top with two buttons, and a red line of ink runs out with the time to answer. It lies over everything, the menu and the tool for building too, and nothing under it shows through or takes its clicks. It is there over the picture at the end of somebody great as well. The paper grows downwards with long words. A match that is ready goes before all others, then how a mission goes on, and of the rest whatever was asked last. The others wait behind it, where the edge of another sheet shows, 7 units further (ours), and can run out there. Red words like "Out of range" stand 14 units (ours) below the paper meanwhile. The user approved both on 25 December 2026. For 0.4 s after a question comes a click is no answer (ours): it was meant for what was there before.
- **Effects** in flat steps with hard edges, brightest in the middle.
- **Speed lines** from the edges of the picture while your own great blow winds up and when a heavy one lands, not for ordinary buttons. Twelve new drawings a second. They stay out of the middle, where the fight is.
- **Impact frame.** For 0.09 to 0.12 s all is black and everybody in the fight white, for those who take part in the blow. For ultimates, and for a great blow of a melee that finds its target stunned or thrown, at most once in 3 s.
- **The finish** of a great opponent (`client.view.finish`): 3 s on a stage of its own with nothing on it but the fighters, a red sky and his moon, between two edges of torn black paper. The cut is in the picture, never in the world.
- **A shadow** behind somebody (`client.view.shadows`): two dark tones, a faint line where the body turns away, and eyes that burn. One sheet of dark glass and not many: a point of it is coloured once.
- **A title in gold** (`client.titles`): broad strokes, a sweep of the brush under them and the sign of a vow. It must be known without its colour. A plain title is thin and quiet.
- **A realm** (Overgrowth's; the user, 23 December 2026): while a great power lasts, the world is drawn in another style (`art_styles`), and every pixel asks which drawing it belongs to (`styles.glsl`, `realms.glsl`).
  A ball with a torn edge grows from where the power began and falls together at its end. People, effects, marks and danger on the ground keep their own drawing. Only a picture: walls and rules stay.
  Its colours leave red to danger. A new class's world is a row, and a new pattern when it needs one. Two at once: the one that reaches deeper wins at each place.
  Every enemy inside it has a pale ring at the feet (`client.view.inrealm`), so that nobody is lost among its lines.
- **In a crowd** (`crowds`: more than three on a side; `client.view.crowd`) what fills the whole screen does so only for whom it concerns: whoever casts it, whoever it hits, and whoever stands in it. For the others a realm is a ball
  of 12 yards at its place, and it opens and closes in half a second when one walks in and out. A black frame, its shaking and the lines stay with the two. One of them at a time: no flash and no lines while a realm covers the screen, no lines
  over a flash, a cut or a dark sky, and none for the dead. One's own realm goes before others. A realm loses 0.6 of its lines and light there, so that opponents stand out. Between up to three on a side nothing is different. The numbers are ours.
- **Day beside night:** `moonrise` in `daylight` is the horizon away from the sun. There the stars are out and a full moon has risen. Without it the sky is the same all around.

`ink` in `daylight` turns the first four on. Without it the light is ordinary, as for the set `wow`. Lines, camera and impact frame follow `local/shake.txt`: at 0 there are none, and the border of a realm is not redrawn, for people who cannot bear flashes.

**Stand-ins, since 19 December 2026:** the content set `free` uses assets that anyone may use, and `wow` reads the developer's own 3.3.5a client, whose files are never distributed.

**Spell effects and glow are allowed** (the user, 19 December 2026), since the fight has to feel dramatic. Bodies and places are stand-ins until we have our own.

## Characters

- **A body for each spec,** modelled wholly by our own scripts in `apps/cook/bodies` on the same skeleton, so every clip plays on everybody. Between 9,500 and 13,000 triangles, flat colours that belong to the mesh, no picture. A spec is known by its outline from behind, since that is what one sees: exhausts, cables, a talisman on the back, crystals, blossoms, hair that floats, a lens in a bow.
  Each class is one people: the same steel and orange light, the same red seal strokes and paper, the same collar and drawn lines, the same bone and flesh. Who they are: [PLANS §44](docs/PLANS.md#44-bodies-for-everybody-built-on-the-night-of-24-december-2026-while-the-user-was-away).
- **The first anime body** (the user approved it on 23 December 2026): `living_weapon_melee.mesh`, modelled wholly by our own scripts on the same skeleton, so every clip plays. Just under seven heads tall, with a drawn face, hair over one eye, a vest of bone, and flesh that has grown over the forearms and out of the lower back.
  Its colours are flat and belong to its mesh. Face, eyes and mouth are one layer of triangles whose edges are the drawn lines, so nothing flickers.
  **Known faults, for later:** hair and coats are stiff, and each face has one expression.
- **Equipment:** a plain weapon in the hand, when the character fights with one.
- Somebody who is not played can have a body of their own: `look` in `people` and in `bodies`. The server sends the number with whoever appears, as WoW sends its display number. The same way is open for outfits of players.
- Who is who comes from the UI: a name and health bar overhead, and a thin ring under the target.

### Playing a movement clip

The base clip owns the feet and the turn of the hips. Its clock and its blend are separate.
A strike, cast or flinch keeps its own timing over that base. A change to the stride must preserve
the choice and timing of combat motions and sounds, including when several sounds compete for space.

For a grounded fight loop, the feet follow the horizontal distance covered after collision.
A blocked body uses its existing ready or idle stance. With no new movement sample, keep the
previous direction and stride phase while blending in real time. Each step belongs to its own
direction, even if a reversal fits inside one picture. Discard distance during a hit pause.
At takeoff, finish any grounded contacts before showing the airborne pose in the same picture.
An idle or ready body at a wall reacts to a hit like any other stationary body.
Air, landings and actions retain their time clocks. The observer estimates distance from the same
history as the displayed position. A correction to an old position contributes no stride.

**A class may have clips of its own** (`class_motions`): a clip from another file with exactly the same joints takes the place of the common one, for that class only. Whoever has none
keeps the common clip, and so do people with a body of their own. While a foot of such a clip is down it goes straight back at the `groundSpeed` of its row, so it stands still on the ground at any speed.

## Environment

The same rule: ordinary things in their natural shape and size, without surface detail.

| Thing | Looks like |
|---|---|
| Ground | Smooth, gently rolling terrain. No blocks, steps or visible triangles |
| Trees, rocks | A few natural, realistic models, repeated and turned |
| Buildings | Plain walls, roofs, doors and stairs at real size |
| Water | A flat, still, slightly darker surface |
| Sky and light | As above |
| Material | Flat. Ground and walls darker and greyer than the bodies, so that these stand out |

- A character must always stand out from what is behind it, in sun and in shadow.
- Place things because the fight needs cover, height or a route, never as decoration. A place where nobody fights is dressed to look alive.
- Use few models. The first map needs ground, one tree, one rock, one wall set and one stair.
- The first map has a slope, a wall, a ledge, a pillar and a pool, each in its natural form: a hill, a bank, a column, a pond.
  They exercise height, sight and water from the start.

For the Studio server test, show the small arena's existing collision triangles in plain grey. This development view
reads the same map rows as the server. It has no separate scenery model. The offline map viewer still uses the client's files.
The action bar and the frames beside it stay whole in a narrow window: the interface scale is at most
the width of the window divided by the width of all three (ours).

**The second action bar** (the user, 23 December 2026): two more rows of twelve, down the right edge as WoW's two bars there, with the third row outermost. It is off until the player
switches it on in the menu, begins empty and without keys, and shows its empty places while it is on, so that something can be put there. Nothing new is ever put on it by us.
Its keys work also while it is off, as in WoW.

## Effects

Particles, glows, trails, flashes and screen shake are allowed where they tell something about the fight: a wind-up, a hit, a buff, a transformation. A body must stay
recognisable behind them. They belong to the client: the rules never wait for an effect. Their pictures are made by people and credited, as every other asset.

`spell_visuals` selects `visual_kits` for aim, launch and flight from the caster, impact and ticks on the
target, and the aura and its end on the affected body. The interrupt kit plays on the interrupted caster.
Each `kit_effects` row selects a shape and a point on the chest, main arm, hand, blade or feet.
Rays and whips end at the target's chest. Use untextured triangles with vertex colours. Keep the target mark and bars.
Cold white-blue and dark red with black come from the user's description. No reference picture is an asset.

Use the same clock as the displayed cast. An optional `aimMarker = swing` in `spell_motions` blends
into the aim clip at its swing marker. Hold that frame without reporting markers for as long as the cast
winds up. Retain the same variation for the thrust. Validate every variation against the row at load time.
An ordinary attack during the hold keeps its sound and number. Its animation cannot replace the pose.
The legs keep following movement. Cancellation clears the pose and glow without playing the strike.

**Effort and blows bend the finished pose** (`body_strains`, all numbers ours, agreed on 22 December 2026; the wind-ups of Open Core, Execute and Regrow were changed on 26 December because the body sank into the floor, and so were 17 strikes; the user has not seen that yet). A row belongs to a wind-up, a strike or a blow. The hips sink and the feet
stay, so the knees bend, but nothing goes below the ground: a clip that kneels gets no sink. Only the strikes of Gravity, the second Meteor and the chambered Pile Bunker reach into it, for they are blows into the ground. The shoulders draw back and tremble in the last fifth. A strike may go faster until it lands and then stands still in its end pose; running or the next ability ends
that at once, an ordinary attack waits for it, and its number and sound with it (0.15 s at most, however long the pose). The rows of a blow only widen the view: from 3.3%, 6.7% and 12% of all health.
A freeze at contact holds all of it. A bend never leaps: a new one begins from where the last one has the body, and
a cancelled strike lets go from there. Every ability that has a strike of its own has rows.

**Whoever is hit shows it, whatever class** (`hit_reactions`, a trial, all numbers ours, section 64 of PLANS.md). Light, heavy or thrown, from four sides, at the contact. It bends the finished pose the way that the blow went, so it stops no ability and moves nobody:
both feet stay, but for the one that catches a heavy blow. It lets go within 80 ms when the player strikes or walks; being dragged is no step of the player's. A heavy one at most every 0.8 s, and what comes sooner is light.
**A class may carry its weight** (`class_bearings`, a trial): the hips follow the feet a little late and slide on when they stop, by at most 0.17 yards. The feet, the circle, range and collision are never late. A row with an aura of the class changes how it stands: lower, shaking, with a hanging head.
**A wind-up may end in one strong shape** (`aimMarker = end` in `spell_motions`): the clip runs with the displayed cast, however long that is, and its last pose stands for the last 0.1 s. Nothing takes longer.

**Every class stands in its own way** (`stance` in `class_looks`): living weapon low, machine with its fists up, psychic calm, curse user bent forward. Within a spec each ability has a movement of its own.
**The cut** (the user, 23 December 2026): a great blow on somebody open cuts the world in two after its black frame. Floor, walls, pillars and sky part along a leaning, uneven line that runs from the attacker through the target, and something looks out through it (`openCutMs`, `cutStyle` in `visual_kits`; `cut.glsl`, `behind.glsl`). Nothing is lifted, so nobody is hidden by it. It springs open in 60 ms, creeps on and snaps shut. The numbers are ours. Only Impale has it. People, effects and danger on the ground are not cut, and walls and rules stay where they are. It follows the setting for shaking and comes at most once in 3 s, like the black frame.

**The camera** comes closer while your own ultimate or great blow winds up (`closer` in `visual_kits`, percent) and widens when it lands (`widen`, `widenMs`). `blackMs` is the impact frame, `openBlackMs` the same only for a critical hit.

A timed strike takes over at the swing marker, holds just before contact
for at most the row's hold time and passes the hit marker once on confirmation. When it replaces a swing, keep the
auto attack's result and sound. On a hit, even one fully absorbed, restart the pose pause for both bodies in all
views. Keep steering and movement live and let stun and death take precedence. Only the participants' cameras shake.
`local/shake.txt` scales this from 0 to 100 percent, default 100. All effect timings and dimensions in the rows are ours.

A kit with `atSwing` belongs to the individual strike, even in a queue. Start its trail at swing.
Wait for both hit marker and confirmation for its landing sound, flash and reaction. If the motion
is cut off, show the confirmed contact immediately. Damage numbers and health never wait for these kits.
A missile leaves on the clip's release event and follows the target. Its result comes from the server.
Keep the last drawn landmarks of units still in sight across a change of numbers. For confirmed missiles,
allow the game's flight time from launch before counting the existing second for a missing result.
A new confirmed launch by the same caster of the same spell at the same target retires an overdue
missile. Its result has no strike number and the second flight can be shorter than the first.
In an aura kit, a row with `minStacks` starts at that count. At a given point and kind, show
only the highest eligible threshold. A hand glow follows the same attachment as a held item.
The action button shows stored uses at the bottom right, including zero. When it is empty the ink rises until the next use.

State kits follow the aura on each target. Refresh keeps the shape. Only periodic damage starts a tick kit.
Keep the body visible with several sets of crystals by spacing them apart and showing up to three sets.

A full stack bonus lights the matching buttons for the owner. Match the effect's tags even on cooldown
and without a target. A refresh keeps its phase. How it looks: "The fight interface" below. See audit 21 on the newer client's button alerts.

A sweep fills the blade's path from hand to tip. Smooth both edges between samples and tear only
the outer edge when the row asks for it. Keep ordinary trails separate. At load time measure plates
against the selected body shapes and attached armour. Omit a plate if its part is absent.
Follow each joint in the pose. Draw only the front faces of plates and round tendrils, farthest
plate or segment first across all bodies, before the flashes. Leave other effects in their original order, after the clouds of dust.

`client.view.matter` draws what is loose: rocks, smoke, flames, cracks, air waves, a dark ball, lightning and afterimages. A piece's place comes only from its number and
the age of its effect, so that every viewer sees the same and nothing is stored. `hoverYards` lifts a body in the picture only.
What glows says something about a unit; stones and dust may stay a second longer than the hit.

**Drawn, not photographed** (24 December 2026, ours until the user has seen it): flames, smoke, rings, the teeth of dust round a great blow, lightning, rays, chains, trails and the star of a hit are flat colours with hard edges
(`client.view.drawn`, `client.view.lightning`, `drawnSolid`). They become small, thin or hollow instead of pale, and what flickers is drawn anew 14 to 22 times a second. A star opens from the middle, and a large one is open from the start.
**An aura burns behind its body,** to the left and right, and curls outwards, so that the body stands dark before it and one still sees one's opponent between one's own flames. Smoke that lasts is behind the body too.
Nothing of them is thicker on the screen than it would be 6 yards away: what hits oneself must not hide the fight. Clouds are drawn before everything else, the farthest first, so that stones, flames and stars come out of the dust. After the heaviest blows dust may hide a body for about a third of a second; the name and the health bar stay.
Crystals, spikes, bones, projectiles and the beast are cut stones (`client.view.shapes.cut`): a black line, and each face one of three flat tones. A shield of plates has a black line, a rim and two tones,
and what fades sinks into its base. A crystal in the kit of a wind-up grows until the blow: the blade itself, or crystals out of the body. In the kit of a launch it shoots out of the body, from `mainArm` out of the elbow, and in that of a hit it sticks in whoever was hit; `riseMs` and `fallMs` are its way out and back. In flight `count` crystals fly side by side, `spread` yards apart. A glow wider than a yard at the chest is a bubble with a drawn rim. Crystals within 4 yards of the camera become smaller, and none is left at one yard.
Only light keeps its steps: glows, hazes and what a cast gathers.

**A blade of light** (the curse user's melee spec; asked for by the user on 25 December 2026, played and liked on the 26th; every number is ours): `client.view.bladelight`. Its counterpart is Kuwabara's Spirit Sword, Yu Yu Hakusho: light out of a fist, never quite still.
- `blade`: a white core with a coloured edge that flares, out of the hand for `length` yards, or along the weapon that is held if there is no length. In the kit of a wind-up it grows until the blow, so that the enemy sees it coming.
- `fan`: a crescent behind the swing, wide, full and white where the blade is, then its colour, and behind that a torn point, at most `trailLength` yards long. Hard steps, no line round it, open towards the hand so that the body stays free. It thins away instead of becoming pale, and where it lies before one of the two bodies one sees through it.
- `scar`: a cut where the blade's line meets the ground, a wall or a pillar, but nothing that one can see through, for that is not drawn everywhere where it is solid: white, then in its colour, then dark, at last thin. Each piece runs out into a point. It is no ring, for a ring on the ground means danger.
  Both follow the strike alone: an arm that reaches back turns the other way, and that sweep goes when the strike begins (`client.view.swing`).
- `sparks` and a flash where a defence stops the blow (`stopped` in `spell_visuals`, on whoever stopped it): parried, countered, immune, or more than half of it absorbed. The sparks lie over everything else, and the kit of the hit does not play. They tell a fact and change none.
- `lights`: so many yards around an effect are lit in the colour of its edge, added to the light that is there, so that it shows by day too and in an awakened world. A body takes it as one flat tone with a hard edge, on the side towards the light. Only a strike and a stopped blow have it, never a lasting state.
  The shaders look at the eight strongest at once. The strongest at a place counts whole, and the others only fill up to what one full light gives. On bright ground there is less of it, the colour is never cut off at white, and what was darker stays darker, so that the drawn lines of the ground can always be seen. This is no bloom: it falls only on surfaces, never on the air.

Spikes in a ring stay where they started and take their radius from the targeting row. The slow,
stun, root and shield are separate shapes on the body while their auras are present. The removal
reason selects a break or an expiry. A successful interrupt can scatter a charge in its own colours.
A stop for another reason does not scatter it. Only a damaging spell with a big-hit kit pauses clips.
A launch may shake the camera too, by its kit, for those who take part. `forAll`: for everybody who fights there, and never for whoever only looks on.

**Not allowed yet:** bloom over the whole picture, colour grading, and animated foliage. WoW's stand-ins keep their own textures
and props. Plain distance fog is allowed, because without it the edge of the terrain shows.

## How a fight stays readable

- **Animation:** idle, walk, run, strafe, backpedal, turn, jump, fall, land, attack, cast, hit, stunned, die.
  Feet must not slide (in WoW they do when backpedalling or stealthed). An own instant attack starts on the frame after the key press, a white swing
  with the server's result. The legs keep running while the upper body strikes.
- **UI:** cast bars, health bars, plain damage numbers, a combat log, the reason an action failed.
- **Sound:** a few plain sounds: step, swing, hit, cast, fail.
- **Area attacks:** a thin flat outline on the ground at the true size, drawn as UI.
- **With more than three on a side** (`client.smallframes`) everybody has a small frame: name, health, cast and at most two marks, friends on the left and enemies on the right.
  Plates of everybody but the target are 0.7 times as large. All else is in the target's frame.
- **A place to hold** has a light over it in the colour of its holder (`client.view.placelight`), seen over every wall. It begins 7 yards up and hides nobody.
- **A map for matches** is dressed on its solid things: what looks solid is solid to a tenth of a yard, nothing on the floor is thicker than 0.0041, and nothing behind the walls comes
  between the fight and a camera 50 yards away. `apps/studio/test` measures it for `old_crossing`.

## Where assets come from

Human-made models and motion under a licence that allows shipping, changing and redistributing them, preferably CC0.
**AI-generated models, textures, images or animation only with the user's approval** (the user, 19 December 2026), asked for each one before it is added to the repository or the game.
An agent asks; it never decides this itself. Its row in `assets/CREDITS.md` says that it is generated and with which tool. **Characters may be modelled by our own scripts in Blender** (the user, 23 December 2026, after a trial of one head with three hairstyles). Before, characters modelled in code were forbidden. The user looks at each new body, head and hairstyle before it goes into the game, and none may be the likeness of a character that exists.
Scenery may be built from simple shapes that stand in rows (`thing_pieces`: boxes, columns, balls, roofs, stairs), as the village Tomoshibi is. That was forbidden before; it was changed on the night of 22 December 2026 while the user was away, and is for the user to confirm.
What players build with (`world_…` in `thing_pieces`) follows the same way of drawing, and three rules more: a piece has a trim or a bend that breaks the box, colours come only from the twelve of the mood, and only the thirteenth glows.

**The training post** is a body like those of people (`apps/cook/bodies/training_post.py`), since it is a unit, but all of it hangs on the one joint that no motion moves: a trunk with straw, ropes, strips of paper and a painted target towards whoever comes.

Each file gets a row in `assets/CREDITS.md` with its source, author and licence, checked on the download itself.

Look first at (licences still to be checked): Blender Studio's human base meshes, MakeHuman, and Quaternius's universal animation library.

## Keeping it replaceable

- `game` never names a model, animation, colour or sound. It emits events with ids; tables read by `client` choose the look.
- Ranges and timings are gameplay data. They never come from a model or an animation. Collision comes from a map's own collision data, also WoW's,
  which is imported as map data. It never comes from the visible mesh.
- One skeleton and real proportions from the first day. **Yards everywhere**, with WoW's axes; our own later art is converted on import. Later bodies, clothes and armour use the same skeleton.
- Replacing a model is a change to a table and a file. If it needs a change in `game`, the boundary has leaked.

## When this ends

Final art starts only when all of these hold:

1. People other than the author ask for another round without being prompted.
2. They can say why they lost.
3. Each class has real choices, not one best order of buttons.
4. A fight is still interesting after 20 rounds.
5. Section 7 of [GAMEPLAY.md](GAMEPLAY.md) passes: new content needs no code.

Then choose the style from references, finish one character and one place, and play with them before making more.

### The free set

A licensed mannequin, one flat colour for each mesh and a tiled court. Where a motion is missing, `data/free/motions.txt` names another,
such as reversed walking for backpedalling. See [credits](assets/CREDITS.md).

For the free set, Studio loads `held_items` with the bodies. Each row gives the class, hand,
rigid mesh and WoW weapon kind. The hand selects the same attachment and finger mask as for
an outfit. The weapon kind selects the ready stance, auto attack, parry and sound. An empty
hand needs no row. The same mannequin and motion rows serve both classes, including the
unarmed hook. Each weapon has a `colour` of its own.

The offline importer writes MSH5, and older files in MSH4 are read as before. If the GLB has vertex colours (`COLOR_0` of glTF), the mesh carries those, at most 256, and one number for each corner that says which.
Otherwise the whole mesh has the `colour` of its row, as the mannequin does. A colour's fourth part is 255, or 128 if it shines by itself: no shadow falls on it. With 191 only half of the shadow does, so that faces can be read at night. In a body's script that is a star or a plus behind the code of the colour.
Behind the colours is one byte for each, its area: 0 the material's own, 1 cloth, 2 edge (none in MSH4, where all are 0). In a script that is the first word of the colour's name. `dyed` in `assets/dyeing.d` gives a mesh other colours for both areas:
folds stay darker and lights lighter than the rest, and what is the material's own stays as it is.
A change of body (`body_changes`) brings a mesh of its own in its own colours, or else the same mesh in the colour of its row. Normals are those of the file: they may be drawn by hand, as on a face. Attachment points are in the body's bind pose. The grip
clip supplies the fingers, so a change of action does not release the hilt. Named markers
in a clip give steps, reaction, swing and contact times. They only affect presentation.

Dash uses F outside the action bar, the existing grounded movement, refusal messages
and a temporary Sprint launch sound in each set. No separate cooldown widget or clip.

### Movement after a hit

The wound and its freeze belong to the hit, even at a wall. Movement alone never
adds a wound. On forced travel keep the stationary support under the existing
reaction or action. Ignore horizontal displacement for gait, foot sounds and
hip turn. Keep a real jump and landing. Use the actual sampled interval on the
existing clock. A correction has no steps of its own.

### The second jump

The jump clip begins again, and the foot finds something in the air. A row for each class says what (`airJumpKit` and `airJumpSound` in `class_looks`), for the player as for everybody else in sight:

| Body | Kind in `kit_effects` | What one sees |
|---|---|---|
| Machine | `jet` | Fire bursts from both soles and stays under them, with sparks, and dust on the floor |
| Living weapon | `stilt` | A tendril of flesh shoots out of one foot, kicks the ground so that it cracks, and is drawn back in |
| Psychic | `rocks` | Steps on rubble that breaks away and falls to the floor |
| Curse user | `charm` | Steps on paper charms that burn from one end to the other |

Under all of them a ring of air is pushed away (`gust`). It is drawn by code in `client.view.footing`. The marks on the charms are no writing. The camera shakes a little and widens by 2 degrees, only for whoever jumps.

## Stored power and transformation

Show confirmed secondary stock separately from the primary. A resource stage
is distinct from a full stack proc and from an active transformation. Derive
sustained signs from the latest visible state, including on entry. Only actual
launch plays a one-shot. No change to gait, travel, camera, scale or reach.
**Except creatures** (ours, a trial): `size` in `bodies`, and `body_changes` for another size and colour while an aura lasts. The size goes over within half a second. The strides follow it. Reach is a rule and stands in `creatures`.

**A boss** (the user, 22 December 2026: "straight out of anime, taken to the extreme"; everything drawn by code, all sizes ours). A row of `spell_visuals` with `without` shows its state only until its unit has that other aura: so armour goes when what was inside steps out.
A kit with `forAll` shakes and blackens the picture for everybody. `rays` is light that breaks out of a body to all sides, for an armour that is open. Horns are crystals at the point `head`.
**What strikes from the ground** breaks out all over its place when its time is up, whether somebody stands there or not (`client.view.outbreak`): the crystals of a `ground` kit that have a duration. `travel` is how many milliseconds later each yard from the middle follows. If the place goes before its time, nothing breaks out.
**The ring of teeth** (`client.rings`) hangs over the head of whoever learns, or beside it when there is no room at the top. The teeth have the shape and colour of the kind (`kind_looks`); the band around them empties as it is forgotten.
Full, the teeth meet in the middle, the ring shakes, and spikes of its colour stand behind it. Broken, the teeth fly off, and a white and golden star burns there as long as the opening lasts.
**What is already lost** (`client.doom`): the part of a health bar that lines will take is black with a red thread, on both frames, before it happens.
**A word that must be obeyed:** a row of `spell_looks` with `shout` stands across the screen of the two whom it concerns, high enough to hide nobody, and breaks when it is disobeyed. A strong control says its name so only to whoever put it there.
**What holds you** (`client.held`): a card over the buttons with its name, its time and what ends it. It opens with the white flash of a button that is ready again, 0.3 s. Nothing sweeps over the middle, where the enemy stands (the user, 25 December 2026).

**The boss bar** (`client.bossbar`) lies across the top: the same bar that breaks, a notch where a phase begins, and the ring at its left end.

**Texts over the fight are small** (agreed on 25 December 2026): the name on a plate is never under 12 pixels, its level 11 and a cast on it 10 (`leastPixels` in `text_styles`). While the paper that says what holds you stands there, your own cast bar is away.

**Numbers of blows** (`lettering.d`, `worldtext.d`): our own, drawn by code, without a font or a picture. Each digit is a few strokes of a broad brush, drawn anew twelve times a second.
The share of all health that a blow takes is its force, and 14 percent is the most. Force decides the size (1.02 to 2.21 percent of the window's diagonal, a critical hit 1.15 times that), the time (0.6 to 1 s), how red it is, and how hard it lands.
Up to 4 percent: flicked aside, and thins away. From 4: digits stamped one after the other, and cut in two at the end. **From 10, and for the blow that kills, and only then:** a jagged star behind it, it falls from three sizes up and shakes, and it shatters. What you take yourself stands only on your frame.
Nothing ever fades. With `local/shake.txt` at 0 there is no star, and the numbers neither shake nor flicker. The star reaches at most a quarter of the diagonal to each side, and an eighth up and down. The user asked for it on 22 December 2026; all numbers are ours.

**The middle belongs to the fight** (the user, 24 December 2026: text and interface covered it, and nobody could see where the opponents were). The camera starts 20 yards away and goes out to 50 (the user, 25 December 2026). From there fog begins behind the body as from close by, a plate stands wholly above its head, plates that would cover each other go up to stand over one another (from 24 yards on, wholly from 32, `client.platespread`), and a place needs ground around it until the fog closes: for the court a plain (`court_ground`). Pictures beside the body are 122 high and faint. They stand out while something is ready: an ultimate can be used, the last part is open, the bearer is awakened, or a warning runs. Awakened they are 1.25 of their place (`client.sides`). There is one error line for 2 s, and
the call to choose a talent stands over the target's frame. An enemy outside the picture gets a red arrow on a wide ring around the middle, the target a larger one (`client.pointers`). It knows what the plates know: nobody in stealth, but whoever is behind a wall.

**Windows** (24 December 2026): spellbook, talents, menu, keys, macros and friends are the dark panel of the unit frames, with a black edge, a lighter head and one line under it. Rows of `widgets`, three colours: `windowEdge`, `windowHead`, `windowRule`.
The spellbook says under a button what else it can be and when ("50 Heat: Shock Palm", "Also Crack, Grind"), and the tooltip says it in full (`client.turns`). It is read from the rows that change the button, so a new form needs no text of its own.
The abilities stand under seven headings, in the same order for every class, and the book is as high as its class needs (page 63 of docs/PLANS.md). Small bone-coloured signs, drawn by `apps/cook/icons/book_signs.py`, say what else an ability does. Point at one, and those that set it up get a whole frame with an arrow out, those that it sets up only corners with an arrow in, and words under both: it reads without colour.

**The small buttons** (the user, 25 December 2026: these belong on the screen, not only in the menu) stand three beside each other in the lower right corner: character, bags and spellbook over talents, friends and what I show, and above them, from the right, the red door and the hammer where they lead somewhere. Dark leaning panels of 28 units with a thin line, and a bone-coloured sign drawn by `apps/cook/icons/button_signs.py`; only the door is red. No words but in the tooltip. While its window is open a button is pushed in and light at the edge. In a fight the group is pale and takes no click. It never lies on another frame: on a narrow screen (4:3, 16:10, 1280 by 720) it stands above the frame of the target and all that belongs to that, always, and not only while somebody is selected. After a press and after an arrival the door is shut, and dark, for a second.

**Small icons** have smaller copies of themselves, made when they are read (`readSquare`), and lose 4 percent at each edge, so that nothing falls to pieces at 14 to 28 units.

**Ordinary buttons are quiet, great ones huge** (the user, 24 December 2026). A kit is great when it belongs to an ultimate, has a black frame, widens the view by 8 degrees or more, or is part of such a blow; and so are Beam, Launcher, a throw, a wall that somebody is thrown into, the third Slash and Strike, and a cast that is interrupted. All others have a flash of two thirds,
about 60 percent of the sparks, stones and clouds, thinner rings and 60 percent of the shaking. A new kit follows that. A ring that shows how far an ability reaches keeps its size, and sounds, pauses and times are as they were. What burns or grows on a body for as long as a proc lasts is a quarter to a third shorter, since it stood before both fighters.

**Its arms are its weapons:** as a whip or a drill both forearms are drawn as one, instead of the blades (`lash` and `drill` in `kit_effects`, `client.view.limbs`). The whip drags on the ground and curls, with knuckles of bone. The drill turns. Both have the black edge of everything solid.
The melee's weapons are two long blades that grow out of the forearms (`forearm` in `held_items`: the mesh lies along the arm, from the elbow on, and moves with it). It holds nothing.
For the living weapon, growths are small red spikes on the forearms (melee) or blue crystals on the shoulders
(caster), one for each that is left. Strain is tendrils from the waist or a light in the chest, by quarters.
Overgrowth is a brighter raised fan, even when the stock is empty. The layout and all sizes are ours.
Keep the centre line clear of the face.

**The fight interface** (the user, 22 December 2026: bar and frames looked too much like WoW's, and nothing may be generated by AI: "Code it"). All of it is ours and drawn by code with a broad brush: `client.ink` has the
strips, strokes, stars and cracks, and no picture is used but the symbol of an ability. The rows in `data/ui/widgets.txt` give places only. Both sets have it.
- **A button is a leaning panel** with straight edges and a thin rim. The symbol leans with it. Each signal has its own form, so that several can be told apart at a glance:

| Signal | What the player sees |
|---|---|
| A bonus is building up | Strokes in the colour of the class close around the button, one for each step |
| The bonus is full, or the power that a strong ability takes is there | One closed line that shines |
| **A proc,** or a spell that costs no time or cannot be avoided now | Flames in the colour of the class behind the panel. They sink as its time runs out. When luck lights up this very button, the panel is thrown forward once and flashes |
| **The ultimate is ready:** paid for and recovered (`great` in `spell_tags`) | A golden star with eight points, slow and heavy, the largest of all. Nothing else of our classes is gold |
| **An enemy casts something that this button stops now** | Red spikes, and the panel shakes. Interrupts, silences, stuns and the bite, aimed at the target. Only while it is ready and in range |
| Recovering | The symbol is dark and bright ink rises in it from below. After the shared second of all abilities it is only half dark |
| Ready again | One white flash |
| Pressed | The panel is punched in and black ink splashes |

- **The shape says what it is and the colour whose it is** (the user, 24 December 2026): machine body orange, curse user violet, psychic blue, living weapon white as bone (`glow` in `class_looks`). Red is only for the cast that must be answered. Only the most important button is full size and comes loose: that cast, then the ultimate, then the proc that ends first, then a full bonus. Why a button lights up: `client.lighting`.
- **Two rows of twelve.** An empty place of the second is only there while you carry something. A button that becomes another is stamped, as one that is ready again. One that only becomes the quick form of an empty button is not, but it is when the heavy blow is back. **`showsLeft`** in `spell_looks`: the button shows how long its aura of yours still lasts on your target, as a line at the foot of the picture that runs out, with the seconds, in the colour of the aura's edge (`client.lasting`). A cooldown darkens the whole picture instead. One that needs a full power is lit when it is full.
- **`swarm`** in `spell_visuals` is the look of each of several missiles: they swing out wide and close in on their mark. What they do comes from the server as they arrive.
- **Your frame is left of the bar and the target's is right of it, mirrored**, as in a fighting game: health is lost from the outer ends towards the middle. No portraits, no level.
- **What the enemy has left:** three marks beside their frame, way out, shield and setup (`tracked` in `spell_looks`). A mark jumps and goes dark when you see it used, and fills again until it is ready. Nothing hidden is told.
- **A frame is one dark panel** (the user, 24 December 2026: the frames looked sloppy). The name, health, power and what fills beside it lie under each other, all 268 wide, with their numbers in them. The outer edge has the colour of the side. The mark of the vow and the stars stand in the row of the name, and control and what the enemy has left in straight rows of 24. Friends, enemies and focus have the same frame, smaller.
- **Health has the colour of the class** (the user, 25 December 2026), because clothes need not show it: on every frame, and on the plate of an enemy (`colour` in `class_looks`): living weapon pink, machine body yellow, curse user violet, psychic light blue. A friend's plate stays blue. Whoever has no class of ours keeps the old colours. The number in the bar is white with a thick black outline (`healthText`), so that it can be read on all four. `glow` is only for buttons.
- **All edges lean alike** (`leans` in `client.ink`), in frames, bars and plates. Bars have smooth colours, a little lighter at the top.
- **Health drains.** What is struck off flashes white and drains away in red within 0.55 s. A blow of 7% or more cracks the bar thinly for 1.5 s. Under 25% it is red and beats. The bars of a boss and of a duel are the same.
- **Plates over the heads** show how much is gone, and the target's has a pale edge. A cast stands under it with its name and picture. A name that would lie across a nearer plate is not written, nor that of a cast.
- **Points of a power** up to four are separate pieces. **What fills beside it** (Strain, Heat, Pressure, Malice) is a slim bar at the foot of the frame, and it shines when it is full.
- **The first thing anybody sees** (`client.entrance.sheets`, the program's `porch`) is the place where one logs in, at night, drawn like every other place, with a camera that never quite rests and petals in the wind. Where it stands is rows of the map, `entrance_views`: one view before a character is there, one with the body of the chosen class. What one writes and presses lies on a sheet of ink with a torn red title, like every window. The sheet is as high as what is in it, a line is a strip of paper, and the one main button is the only bright strip. When the place behind changes, broad strokes of ink leave the picture within 0.5 s.
- **What went wrong** stands right under the title on a red strip with a mark of its own, so that it is known by its shape too. What is only said has no strip.
- **A class is chosen by its body:** large, lit by a lamp beside the camera, before a ring of one brush stroke in the colour of its health. It strikes the pose of its row (`class_looks`, `pose`, `poseAt`), stays in it for 2.2 s, goes over into its stance and does it again after 6 s. Under it stand its name in broad strokes and one line on what it does (`says`).
- **The keyboard is enough:** Tab and Shift with Tab go through lines and buttons, where a small star shows who has it, Enter or Space presses, Up and Down go through the classes, Escape goes back.
- **The flag of a duel** has the colours of the health of the two classes.
- **What one is, in one window** (N): the leaves Talents, Nature and Spirits, and N opens the one used last. The vow is on the leaf of the spirits and nowhere else. In a match N opens the talents as a narrow column at the right, so that the fight can be seen.
- **Choose a talent** and **Swear a vow** stand over the target's frame only in calm (`client.reminder`): a vow in the village, a talent before the gates open and between rounds. Never in a fight, on a mission or in a world that somebody built. The cross ends it for that day, and for a vow a look at the leaf of the spirits does too, however one came there.
- **The technique is chosen in the same window,** in the last row of the talents: "As it is" first, then each technique with what it changes and what it costs. In force it is a mark on the frame like a talent.
- **The vow in force** is a mark on a red panel before the name, on both sides. It swells for a second when a round begins, so that you see what the enemy brought. No list of auras shows them too, and the pointer on a mark reads what it does.
- **After a round** whoever fell lies there for 2 s, and the score has it at once. Nothing counts until the break begins.
- **A duel that one looks on at** (`client.duelbars`), within 60 yards: two wide bars in the same place, the first green from the left, the second red from the right, with their names under them and VS in a star between. The fence is three ropes of light with folded paper on them, and four red posts with a light on top.
- **The score** (`client.score`) is at the top in the middle: the round in a star, and on each side a piece for every round that is needed, yours green on the left, theirs red on the right. One that is won bursts.
- **A cast** is a dark panel with the picture of the spell, its name and the seconds left. A pale line shows from where on a step breaks it. Interrupted, it turns red with a crack where it was.
- **A class's power stands on both sides of your own body** (`sides` in `class_looks`, for nobody but the player; the user, 22 December 2026). The machine has four **cooling fins** a side, one for each quarter of its Heat: they swing open, their slits glow from orange to nearly white, and from 75 they tremble and throw sparks. After *Gundam F91*'s shoulder fins; the glow is ours. The living weapon's melee has one **living blade** a side with an eye for each growth. They open one by one, turn from red to amber when all four are there, and the blade bares its teeth in Overgrowth. After Kokushibo's sword in *Demon Slayer*.
  Since 24 December 2026 every spec has one. **Crystal wings** with a feather for each growth (living weapon caster; the ukaku wings of *Tokyo Ghoul*). A **bud of flesh** that opens leaf by leaf and flowers when full (healer; ours). **Five paper charms** with nails, one catching black fire for each mark on your target (curse user; Kugisaki's nails in *Jujutsu Kaisen*). **Five stones,** one for each piece of rubble (psychic caster; *Mob Psycho 100*). **Broken mirrors** that fill with what Shield has kept (support; Accelerator in *A Certain Magical Index*). While you are awakened each is twice as large and burns.
- **One signature ability for each of eight specs** (the user, 23 December 2026): a shape, a bend of the body and a camera that nothing else in the game has. The clip under it is shared, but with nothing else on the same bar. Execute, Command, Detonate, Meteor, Push, Overload, Beam and Regrow: `client.view.signatures`. Do not use these kinds for another ability. **The four long controls** close round their enemy and open again however they end, each with a silhouette of its own: `client.view.captures`.
- **Two stars in the row of the name** on every frame show how near somebody is to Awakening. They burn down while it lasts.
  An aura with a `warning` in `spell_looks` strikes in **red panels** with its name and the seconds: `alarm` pulses twice a second, `down` is dark and cracked. After the heat meter of *Valvrave the Liberator* that stops the machine at 100; red panels are ours. Numbers and enemies lie over all of this, and the player can move it.
- With `local/shake.txt` at 0 nothing shakes or is redrawn, and the shapes stay.

**Icons** are our own, drawn by code in the ink of the bodies (`apps/cook/icons`; the user, 23 December 2026): black outlines, two flat tones, one great shape that reads at 40 pixels,
and speed lines or a flash behind it. Done for all ten specs, the vows and Narai since 24 December 2026, each in its own colours: bone and mint, blue crystal, green growth and gold for the living weapons; steel and amber, cable blue and toxic green for the machine;
violet and blood red, magenta and paper, gold and red thread for the curse user; violet and stone, white and gold for the psychic; old paper for the vows.

**Buttons.** The icon keeps its own pale colours while the ability can be used. The whole icon is red only when the target
is too far away, and dark when it cannot be used now: too dear, stunned, locked, or the target too near (the last is ours, added by the builder). So no icon is red by itself. WoW reddens only the number of the key
(the user, 21 December 2026). The colours are rows, and the set `wow` keeps WoW's.

An ability that costs the secondary power lights its button when it can be paid. A kit with `leapYards` lifts
the drawn body in a low arc during its path. The feet for the rules, the ring and the range stay on the ground.
`flight` in `spell_motions` is the pose held on the way.
