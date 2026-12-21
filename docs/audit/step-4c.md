# Step 4c · The Rogue on free assets

How held weapons, strikes and their markers work in the free set, with the measured contact times. In use for WoW's Rogue and for the living weapon's melee, which holds the same sword and dagger
(`data/free/held_items.txt`). [Credits and rebuild instructions](../../assets/CREDITS.md). No rule takes a reach, duration or damage time from a clip.

## References

- `WoW/Common/ComponentCore/CharacterComponent.cpp`, `AddHandItem` (2125) and `ComponentCloseFingers`: attach the held model and close the hand.
- `Unit_C.cpp`, `PlayAttackerRound` (13371): the attack by weapon and hand. `PlaySpellVisualKit_PlayAnims` (16974): the ability's motion.
  `UnitCombat_C.cpp`, `HandleCombatAnimEvent` (555): reactions, swings and hits. See [audit 7 §§8–9](audit-7-animation.md#8-attacks).
- `WoW/Source/Ui/ActionBarFrame.cpp`, `GetTexture` (788): the action's picture.

## Data

- **`held_items`** has a row for each item with class, hand, mesh and Item.dbc subclass, as in `weapon_motions`: 7 sword, 15 dagger. The Mage has none.
- **Grip.** Five finger roots for each hand select three joints and a leaf each. The grip samples Punch_Jab at time zero, and only a hand that holds something uses it.
- **MSH2** is little endian. After the bones a u16 count and points: u32 id, u16 bone index, three f32 bind coordinates in yards. In each clip a u16 marker count, then for each marker a u8 length, that many UTF-8 bytes
  and a u32 time in ms, ordered and within the clip. MSH1 is rejected.
- **Recipe.** Attachments are point id, bone name and bind position in Blender coordinates. Markers are name and frame at 30 Hz, with fractions where the edge travels far between samples.
- **Retargeting.** A clip can name another file and pairs of destination and donor bones. Only rotation is transferred. Both rigs face −Y in a T pose; this method needs that and does not solve foot placement.
  Pairs that exchange left and right mirror the clip.
- Grip centres in metres are (±0.844, 0.066, 1.399). The sword and dagger scales are 0.54 and 0.45 before converting to yards. Each blade points along the hand's forward axis.

## Timing

The free clips and their markers are our choices. Cuts hit where the edge sweeps through the front of the body, thrusts at the start of the extended hold, the kick at the foot's first forward peak.
An opponent at the outer edge of melee range may still stand beyond the blade.

| Motion | Source action | Hit frame | Hit ms |
|---|---|---:|---:|
| Unarmed, including Slice and Dice and the bare Mage's auto attack | Melee_Hook | 8.55 | 285 |
| Main sword, Sinister Strike, Cheap Shot | Sword_Regular_A | 7.45 | 248 |
| Kidney Shot with the sword still in hand | 1H_Melee_Attack_Stab | 13 | 433 |
| Off-hand dagger | Mirrored 1H_Melee_Attack_Stab | 13 | 433 |
| Eviscerate and Rupture | Sword_Attack | 13 | 433 |
| Kick | Unarmed_Melee_Attack_Kick | 10 | 333 |

The living weapon's motions are in `data/classes/spell_motions.txt` and use the same clips.

**Sounds** (ours). Ability results arrive at once and their sounds play at launch. On a hit, Sinister Strike, Eviscerate, Rupture, Kidney Shot and Cheap Shot play `sword_impact` at the target, Kick plays
`footstep00`. A miss or dodge has the launch alone. The free set replaces the whole spell sound table, so a missing `land` row is silent; a test sends launch and landing together to catch that.

## Not checked

Whether a person can tell the abilities apart by ear and by sight in a fight.
