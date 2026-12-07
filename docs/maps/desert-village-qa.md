# Playtest report: Desert Village (Qasr al-Rimal), 2026-12-07

Format follows the Claude Code Game Studios `/playtest-report` template, cut down for one solo
Studio session. Tester: Claude, driving the character in Studio play mode with scripted walks
and keyboard input. Build: FPS-Framework branch `claude/project-thread-z19yu5`, place version 17.

## What was tested

| Check (doc §8) | Result | Notes |
|---|---|---|
| Map loads from the M switcher | Pass | Range -> Desert in about 3 s, the player respawns on the Red team |
| TDM round starts | Pass | Teams Red/Blue, 6 spawns each, 3 s spawn protection, HUD shows score, timer and target |
| Rooftop chain N1 -> N2 -> N3 -> Dome Hall -> stair core -> Dome roof (y 24) | Pass | Walked end to end, ending at (2, 27, -55) |
| C2 roof -> north arcade roof | Pass | |
| Outside stair up the south arcade | Pass | |
| Boat house deck -> cellar -> canal bend | Pass | |
| Canal ramp R1 into the canal, and along the canal | Pass | after moving a crate stack that blocked it |
| Canal ramp R2 back up | Pass | |
| Bridge deck and underpass | Pass | |
| Dyer's house stairs to its roof | Pass | |
| Walkway ramps W1a / W1b | Pass | |
| Tea house roof | Pass | after making the house 2 studs longer: the exit at the top was only 1.85 studs wide |
| Vault through a broken wall (K1, C1 south wall) | Pass | Space while walking took the player through into C1 |
| Vault over a low wall (L2, north street) | Pass | |
| Feature placement (34 walls) | Pass | B4 sits at y 12 inside the Dome Hall, K3 and L3 sit on the canal floor |
| Z-fighting | Pass | A scan of every block face found 1,363 coplanar overlaps. 0 visible ones are left; 5 remain under the ground, out of sight |
| Windows blocked by props or stairs | Pass | Lattice grilles removed; three windows that looked onto a staircase were moved |

## Not tested yet (needs real players)

- Kill spread per lane, Dome roof dominance and spawn visibility (doc §8 items 4, 6, 8).
- Breakable and .50 cal walls were placed and counted (3,473 voxels) but not shot in this pass.
  They use the same Destruction code as the test range.
- Stopwatch timings of spawn -> centre.

## Bugs found and fixed in this pass

1. Plank bridges didn't line up with the parapet gaps they cross into (z -74 vs -72): moved the planks and every upper door to z -68.
2. The wall builder dropped an upper door when a lower door overlapped it along the wall: walls are now cut into vertical strips.
3. Canal ramp R1 pointed the wrong way.
4. The second flight of every switchback stair floated in the air: it is now solid to the floor.
5. The backdrop sand covered the canal.
