# Step 4b · A match without an installed game

> **Changed later the same day.** The class of this trial, its abilities and its numbers were nobody's decision and are gone. So are `--trial`, `trial.d` and `data/trial`.
> The body, court, pictures and sounds are the content set `free` now: [how to play](../STATUS.md#playing-without-wows-files). What follows describes commit `ba65a3c`;
> the measurements of the body still hold.

19 December 2026. See [how to play now](../STATUS.md#playing-without-wows-files), [intake](step-4b-assets.md)
and [credits and conversion commands](../../assets/CREDITS.md). The trial is a throwaway balance test.
The user chose the mannequin. The hero, names, figures and court are provisional.

## Where the old content entered the program

| Dependency | Change |
|---|---|
| Server startup, `apps/server` main and house | `--all --trial` selects the trial map, class names and rule overrides. Hash only the selected tables. The same gate, development identity, area settings and match queue work unchanged. |
| Studio startup and `tables.d` | Select the same tables, including the names used in the log. Check the ticket against local class names because both sets reuse numeric ids. Look in the last folder first. An empty table excludes all rows of that type from an earlier folder. |
| Client folder and archive chain | In trial mode Studio never looks up the local WoW setting. `trialFiles` loads the loose directory into a MemorySource before opening a connection. The old modes still call clientFiles. |
| Map, collision preview and light DBCs | `trial.d` reads placements, matte values and daylight from rows. Floor tiles and wall runs are repeated references to imported meshes. The server sees separately authored solids, water and markers. |
| Wardrobe, male human model, sockets, target radius and camera | The body row gives the mesh, eye height and ring radius. The unarmed model has no gear sockets. Fighter exposes the model, fill and held weapon fields within Studio. The existing name fallback uses eye height. |
| Model, joint and motion formats | Blender reads glTF offline. Our importer in `apps/cook/import_scene.py` selects the source mesh and actions, converts coordinates and weights and writes MSH1. `assets/cooked.d` bounds-checks the bytes into the existing Model, Bone and Clip types. No Blender, glTF or Python at play time. |
| Portrait atlas, BLP suffix, font source | `screen.d` also accepts square RGBA images. Trial rows use whole pictures, solid bars and a loose TTF. Font rendering and HUD code stay shared. The filled Kenney circle hid the target's feet. A transparent Tabler ring replaced it, and the Kenney button frame sits behind the icon. |
| Sound archive | Sound rows point to converted 16-bit mono WAVs. The existing decoder, mixer and event routing work as they are. |

No changes to game rules, network messages, prediction, renderer, animation player or UI engine.
The baseline is still useful for regression tests. The trial shares its handwritten combat, movement,
power, diminishing return and match mode tables, plus the tuning and server settings.
It has no equipment, stat conversions, tags or procs. Its rule tables use existing effect kinds only.

## Import and measurements

The source faces Blender -Y. A 90 degree rotation about Z makes that +X. Divide body metres by 0.9144 for yards.
The scenery grid uses one yard per module unit. The tile top is 0.05 above the origin. Its placement offsets
that to put the top at zero. The long wall runs cover 44 yards. The ends span 34 yards including both corners.
The four cover columns use a 3 yard collision diameter measured at the base. The narrower shafts leave a small
margin between the visual edge and the blocker. Single ground plane, no slopes or water in this test.

Use the same world basis on bind and posed joints. Multiply the pose by the inverse bind, remove the
parent's skin transform, and express the result about the bind pivot for `bodypose.toMatrices`.
The importer handles rigid joints with up to four influences per vertex. It samples at 30 Hz, with the
action slot selected and NLA tracks muted. There are 14 source actions and 15 clips with the reverse walk.
The importer keeps 8,546 vertices and 13,743 triangles. The GLB's extra sphere is excluded.

Measured the left ball joint in the in-place clips near contact. In yards, its forward coordinate on
walk frames 6 and 20 was +0.241 and -0.259. That gives 0.500 × 30 / 14 ≈ 1.07 yd/s. Jog frames 2 and 4
gave +0.253 and -0.177, or 6.45 yd/s. Sprint gave +0.148 and -0.501, or 9.74 yd/s.
These speeds drive playback. The simulation owns distance, damage and release times.
The 90 ms blend, clip roles and step markers in `data/trial/import.json` are our choices.
Turn uses idle, backpedal uses reversed walk, stun uses a held hit and unused weapon actions share unarmed
clips. Strafing uses the existing lower-body rotation. These need judgement in motion.
The first hero has no ultimate or bespoke movement yet. Those belong to Step 4c.

## Proof

- Ran release server and two separate release Studio processes with X11 key events, loopback TLS and
  isolated Linux file systems (bubblewrap). No home directory, installed game, WoW setting or import cache
  visible. Only system runtime files and devices, display and sound connections, binaries, project data
  and the local development identity were available. The final delayed run also excluded the old map, look,
  UI and all baseline tables except the five listed above.
- Played through elimination directly and with 100 ms each way, 2% simulated loss and 100 ms retry.
  Selected with Tab. Interrupted a cast, tried again during lockout and while running, used an absorb,
  root and instant hit, then finished with projectiles. Both windows reported the same winner and entered
  the next match over the same connections on the delayed line. Checked the screenshots at narrow and
  wide aspect ratios. The cooldown and moving failures were local. The existing server refusal tests
  still exercise rollback. This run used automated input. Human judgement of play and sound is open.
- `apps/studio/test/engine/apps/studio/test/trial.d` checks the real table values, time to impact, elimination,
  interrupt, shield, root, sight, skeleton, motion, bad bytes, artwork and nonzero audio. The server's
  loopback test also exercises trial tickets and a refused baseline class.
