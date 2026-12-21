# Five minutes with the playable build

Use the build's actual Dash binding. Keep **7** for Lunge. If the two free clients are already open, use them. Otherwise start these in three separate terminals from the ready build root with free selected, server first. Wait for the first client to queue before joining with the second.

```sh
apps/server/server --all
apps/studio/studio online Erna/living_weapon_melee
apps/studio/studio online Olaf/living_weapon_caster
```

Select with **Tab** in each window. Switch focus only after releasing movement. Losing focus clears held inputs. Use right drag to face, **W** to run and **Q/E** to strafe. Allow cooldowns to recover between passes. Keep an existing live session separate.

1. **Pillar first, two minutes.** Use the pillar on the east side above the centre lane, to the left when approaching east from the middle. Park the caster west of it, facing the melee southeast of the pillar with a clear diagonal between them. The caster should be about four yards west of the pillar. Start melee about four yards east and eight south of it. Adjust until running straight north puts the pillar between you. Start ordinary Beam with **3** on caster and switch to melee. Try running north, then repeat with Dash north. Check whether the shot went off. Return to the diagonal. On the next cast, go straight toward the caster instead and try **5** for Lash once close. Did you pass the target, get refused, or actually stop the cast? Avoid using **7** here.
2. **Open lane, one minute.** Stand the caster close enough that **7** is below its minimum. Caster faces melee. Turn sideways, strafe away and try Dash on clear ground. Face the melee again. Is there now a legal recoil on **7**? Repeat with a wall behind. Use melee next and check whether closing with Dash lets **4** Bind land before you run past. This checks distances against a parked player. The recorded equal-speed chase needs simultaneous input.
3. **Keep one exit, two minutes.** Begin near the middle with both players in Lunge range and clear room behind caster. Recoil with caster **7**, keeping Dash. From the new position, compare continuing away and turning across the approach with Dash. On another pass, put the melee at roughly 18 yards, use **7** toward the parked caster and observe the fixed endpoint. Check whether the caster's previous sideways route would have left melee reach. Use the paired trace for the actual moving catch.

A window switch adds unknown delay. Use ordinary Beam for margin and judge whether each action works. The measured fast Beam, matched escapes and reaction timing belong to the paired controls. For a delayed setup, append `--loss` to **both** client commands on a separate launch. To get a fresh round finish the fight and let the server requeue it. Online P and R do not reset.
