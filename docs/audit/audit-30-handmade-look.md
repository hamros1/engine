# Audit 30: what makes scenery look made by hand

For the trial at the gate of the shrine (approved on 25 December 2026). Techniques only: no picture, texture or model was taken. **Opened** = the page was fetched and read by a tool that sums it up; **search** = only the summary of a search.

| Subject | What artists do | Where | What we do |
|---|---|---|---|
| Strokes | Every surface alone, large strokes that "followed the form", hard and soft mixed so that it does not get noisy; edges painted for themselves | A. Nabirenkov, *Creating a Game-Ready Cannon in an Arcane-Inspired Style*, 80.lv (opened) | Strokes along the longest way of each piece, few and large |
| Strokes on wood | Many strokes in colours near the base colour | T. Severi, *Hand-Painting Techniques to Texture a D&D-Inspired Tavern*, 80.lv (opened) | One colour, up to about a fifth lighter or darker |
| Wear | Follows use: was it moved, knocked, handled? Marks lie where things stand | Severi (opened) | Rows with a place: hands, feet, flames, damp |
| How much | 70% large shapes, 20% medium, 10% small | Severi (opened) | Wear only at feet, hands and flames |
| Noise | "Too many little noisy details" make it look realistic instead of stylised; detail belongs at points of interest | F. Vergne (Blizzard), *The Strings of Environment Design*, 80.lv (opened) | The clouds of `worn` are gone where there are strokes |
| Shapes | "Doesn't use any straight lines. The columns are slightly curved" | G. Platner (lead environment artist of WoW) about a contest, Engadget 2013 (opened) | `crook`: the middle strays, the ends stay |
| Modules | Assembled from a kit and then bent, so that nothing looks regular; outlines of grass made less round | J. Lee, *Recreating a Painterly Arcane Environment*, 80.lv (opened) | Three lamps, three trees, three lanterns, four papers, and no two alike side by side |
| Mirrored parts | Details are added after mirroring, to break it | Severi (opened) | One lantern is out, one paper torn, the rope hangs lower at one end |

The user has refused uneven lines (Arc System Works, *Guilty Gear Toon Line Control Techniques*, opened): they were hardly seen.

## Trees

| Subject | What is done | Where | What we do |
|---|---|---|---|
| Cards | Flat cards with a group of leaves on each, 3,000 triangles for a tree, two draws | G. Girardot on foliage, threadreaderapp.com (opened, only its first three parts) | 1,650 to 2,620 triangles |
| Light | Normals from the middle of the crown outwards, so that it "shades like one soft volume"; the inside darker | *Three.js Foliage & Trees*, threejsresources.com (opened); S. Zhang, 80.lv (opened) | Each clump is one ball; dark below, light edge |
| Far away | "Fewer, larger cards" | threejsresources.com (opened) | Fewer from 22 yards on, down to a third, each larger |
| Growing bald | Smaller copies of the picture lose their alpha. Make it stronger until as much is covered as in the large one | I. Castaño, *Computing Alpha Mipmaps*, the-witness.net (opened) | The same |
| Flicker | Cut out with alpha to coverage, and an edge one pixel wide | threejsresources.com (opened); B. Golus (refused, search only) | The same |
| Streaks | none found | ours | A card fades before one sees it from its side |

## What it costs

Measured on 25 December 2026 at 3440x1440, before and after, on the graphics card and in milliseconds. All ours.

| View | Before | By hand | By hand, after the three changes below |
|---|---|---|---|
| Gate | 2.9 | 4.6 | 2.5 |
| Street | 3.7 | 5.1 | 3.3 |
| From above | 3.7 | 4.9 | 3.1 |

The light on leaves is worked out at their corners; the nearest solid thing is drawn first; strokes that have already faded are not worked out. All colours of a thing in one picture halve the draws, 240 to 130 at the gate, and with them the time on the processor.

## The whole village

Measured on 26 December 2026 at 1600x900, in milliseconds, medians of 600 pictures, before the first part and now. The computer was busy, so the times of the processor are too high in both columns. All ours.

| View | Graphics card | Processor |
|---|---|---|
| Gate | 1.17, now 1.28 | 1.26, now 0.69 |
| Street | 1.24, now 1.40 | 1.12, now 0.65 |
| Square | 1.20, now 1.01 | 0.93, now 0.45 |
| Bridge | 1.20, now 1.17 | 1.05, now 0.53 |
| Stalls | 1.27, now 0.82 | 0.75, now 0.33 |
| Shrine | 0.87, now 0.55 | 0.36, now 0.18 |
| From above | 1.26, now 1.35 | 0.96, now 0.60 |

- **Loading the village**: 113 ms before the first part, 438 ms now, medians of twelve in turns on the slow cores of the processor. The review measured 60 and about 300 ms on the fast ones, before the last fifth of the building of shapes was saved. Building shapes takes three quarters of it, and each new kind of thing adds to it.
- **Since then** shapes are built on up to eight threads, and the long table of pieces is read once. Medians of nine in turns on the fast cores, from when the place is asked for until the first picture of it, before the handmade look, with it, and now: the village 81, 297 and 77 ms; one's own world 185, 159 and 45; the old crossing 143, 87 and 26; the court 12, 29 and 4. Coming back to a place costs nothing. The 1,500 things that one's own world can hold add 20. The pictures are the same to the last point.
- **Grass** is no thing of its own: tufts of two or three blades are pieces of the ground, two to four of them in ten yards along walls and before houses and 1.6 at the edge of a way. A blade is 12 triangles, so grass over whole lawns would cost more than all houses.
- **Wear costs triangles**: each worn place cuts what it touches into pieces of a yard. A hollow on a step cut the whole ground around it, so the steps out of the stream have none.

**Did not open:** the handout of the Guilty Gear Xrd talk on ggxrd.com (no connection); the slides of *3D Toon Rendering in Hi-Fi RUSH* (only their title page); the ArtStation round table with artists of WoW (refused). 80.lv's page on Hi-Fi Rush was opened and says nothing on lines or wear. Polycount's "little to no straight lines" on beams is from a search only.
**No source found:** how to keep strokes from shimmering. Ours: they hang on the thing, in yards, and each fades out before it is narrower than two pixels.
