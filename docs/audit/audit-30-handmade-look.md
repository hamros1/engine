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
| Cards | Flat cards with a group of leaves on each, 3,000 triangles for a tree, two draws | G. Girardot on foliage, threadreaderapp.com (opened, only its first three parts) | 1,700 to 2,700 triangles, two draws and their ink |
| Light | Normals from the middle of the crown outwards, so that it "shades like one soft volume"; the inside darker | *Three.js Foliage & Trees*, threejsresources.com (opened); S. Zhang, 80.lv (opened) | Each clump is one ball; dark below, light edge |
| Far away | "Fewer, larger cards" | threejsresources.com (opened) | Fewer from 22 yards on, down to a third, each larger |
| Growing bald | Smaller copies of the picture lose their alpha. Make it stronger until as much is covered as in the large one | I. Castaño, *Computing Alpha Mipmaps*, the-witness.net (opened) | The same |
| Flicker | Cut out with alpha to coverage, and an edge one pixel wide | threejsresources.com (opened); B. Golus (refused, search only) | The same |
| Streaks | none found | ours | A card fades before one sees it from its side |

**Did not open:** the handout of the Guilty Gear Xrd talk on ggxrd.com (no connection); the slides of *3D Toon Rendering in Hi-Fi RUSH* (only their title page); the ArtStation round table with artists of WoW (refused). 80.lv's page on Hi-Fi Rush was opened and says nothing on lines or wear. Polycount's "little to no straight lines" on beams is from a search only.
**No source found:** how to keep strokes from shimmering. Ours: they hang on the thing, in yards, and each fades out before it is narrower than two pixels.
