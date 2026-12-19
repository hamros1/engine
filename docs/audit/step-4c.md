# The Rogue on free assets

19 December 2026. [Artist credits, licences and rebuild instructions](../../assets/CREDITS.md).
The approved pictures and sounds replace presentation assets only. The server still uses the
same loadouts and abilities. No rule takes a reach, duration or damage time from a clip.

## References

- In the developer's 3.3.5a client, `WoW/Common/ComponentCore/CharacterComponent.cpp`,
  `AddHandItem` (2125) and `ComponentCloseFingers` attach the held model and close the hand.
  Studio already knows hand points 1 and 2, the finger roles, and the grip channel.
- `WoW/Source/Object/ObjectClient/Unit_C.cpp`, `PlayAttackerRound` (13371), selects
  an attack by weapon and hand. `PlaySpellVisualKit_PlayAnims` (16974) selects the
  ability presentation. `UnitCombat_C.cpp`, `HandleCombatAnimEvent` (555), handles
  reactions, swings and hits. See [audit 7 §§8–9](audit-7-animation.md).
- `WoW/Source/Ui/ActionBarFrame.cpp`, `GetTexture` (788), resolves the action's picture.
  Our eleven bar entries resolve through the existing spell appearance and sound tables.

## Data

`held_items` has one row per item, referring to a class and hand. Its kind is the same Item.dbc
subclass as in weapon_motions. The sword is 7, the dagger 15. The Mage has no rows. The
existing Fighter supplies the two kinds to both Stage and Sounds. Five finger roots per hand
select three joints and a leaf each. The grip samples Punch_Jab at time zero. Only a
hand holding something takes these rotations. No second grip path was added.

MSH2 is little endian. After the bones comes a u16 count followed by points, each a u32 id,
u16 bone index and three f32 bind coordinates in yards. In each clip, the old step count
becomes a u16 marker count. Each marker is a u8 length, that many UTF-8 bytes and a u32
time in milliseconds. Marker times are ordered and within the clip. MSH1 is rejected.

The import recipe gives attachments as triples of point id, bone name and bind position
in Blender coordinates. It gives markers as pairs of name and frame at 30 Hz, with
fractional frames where the edge travels far between samples. These are our art measurements.
The same file and roles fields can be given on a clip. A different file supplies the
action. For retargeting, clip roles pair destination bones with donor bones. Both rigs
face −Y in a T pose. A correspondence that exchanges the two sides reflects the source
rotations in X. Only rotation is transferred from the differently proportioned donor.
This method assumes aligned bind poses. It does not solve foot placement for arbitrary rigs.

The four existing meshes have identical vertex and index bytes to main at da61474.
The mannequin retains all 65 bone parents and pivots, 8,546 vertices and 13,743 triangles.
The step times, ground speeds, blend and body scale stay as in [Step 4b](step-4b.md).
Our grip centres in metres are (±0.844, 0.066, 1.399). Our sword and dagger scales are
0.54 and 0.45 before converting metres to yards. Each blade points along the hand's
forward axis when the joints are at rest.

## Timing

The existing motion numbers for these actions are WoW's. The free clips and their markers
are our choices. The two cuts use the frames where the edge sweeps through the front of
the body. The thrusts arrive at the beginning of their extended hold. The kick takes the
first forward peak of the raised foot. These are visual contact poses in model space.
An opponent at the outer edge of melee range may still stand beyond the blade.

| Motion | Source action | Hit frame | Hit ms |
|---|---|---:|---:|
| Unarmed, including Slice and Dice and the bare Mage's auto attack | Melee_Hook | 8.55 | 285 |
| Main sword, Sinister Strike, Cheap Shot | Sword_Regular_A | 7.45 | 248 |
| Kidney Shot with the sword still in hand | 1H_Melee_Attack_Stab | 13 | 433 |
| Off-hand dagger | Mirrored 1H_Melee_Attack_Stab | 13 | 433 |
| Eviscerate and Rupture | Sword_Attack | 13 | 433 |
| Kick | Unarmed_Melee_Attack_Kick | 10 | 333 |

The two tips on the thrusts move from 1.002 and 0.653 yards forward on frame 12
to 1.188 and 0.839 on frame 13. The foot reaches 0.856 yards on frame 10, then
recoils to 0.822. The finisher reaches 1.672 yards on frame 13. The existing
animator uses react to start the defender's parry and swing for the weapon sound.
Ability results still arrive immediately. Their identifying sounds play at launch,
including when a finisher shares a body motion. Vanish and Evasion have separate launch sounds.
Sprint and Stealth retain their existing movement without a new strike.

The free set replaces the whole spell sound table. The first pass omitted six landing
rows while separating the launches. On a hit, Sinister Strike, Eviscerate, Rupture,
Kidney Shot and Cheap Shot play `sword_impact` at the target. Kick plays `footstep00`.
These are our sound choices. The existing SpellLanded handler selects the impact
when the result arrives. A miss or dodge leaves the launch audible without that impact.

## Checks

Two release Studio clients and the local release server ran in isolated Linux processes
on a virtual X display. Only project data, the free selection, the development identity,
the binaries and system dependencies were mounted. Neither the installed game nor its
setting nor the Blender input directory was visible. X11 events supplied the input.
Both direct and delayed rounds ran to elimination. In the final round with 100 ms delay
each way and 2% simulated loss the two clients reported winning side 0, with 114 and
93 retries. The two logs together contain a successful cast of every Rogue ability.
The logs also show parried auto attacks and refused casts for insufficient energy.

The tests cover the actual body, sockets, both tips at contact, parry, markers, bad
mesh data, the Mage's empty hands, eleven different button images and eleven distinct
non-silent stereo buffers from the mixer. The listening samples isolate each launch
in one second of mixer output. A person still needs to judge recognition during combat.

The original test stopped at CastLaunched, so it passed even when all six land rows
were missing. The regression test now sends CastLaunched and SpellLanded together
through Sounds and the mixer for each strike. It checks the caster and target of the
two cues, the impact on normal and critical hits, the separate parry cue and the
launch alone on misses and dodges. It compares the stereo buffers as well as cue names.
The test failed against the data from 5517d3e and passed after replacing only
`free/spell_sounds.txt` with the corrected table.
