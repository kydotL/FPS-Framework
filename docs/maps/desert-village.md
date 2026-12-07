# Map: Qasr al-Rimal ("Sand Palace") - Desert Village, 3v3 TDM

Units are studs. +X east, +Z south, ground y = 0. Mirror about x = 0: every west-half entry maps to
east by x -> -x (yaw values unchanged). Items marked **(C)** sit on x = 0 and are built once.
Numbers marked **[G]** are guesses to check in playtest. Coordinates in the tables beat the ASCII plan.

## 1. Overview and player fantasy

A sun-baked sandstone village around a covered market. Three lanes at three heights:
- **North - "Rooftop Row"** (z -86..-46): a street under a chain of houses linked by plank bridges at y = 12,
  ending at the **Dome Hall (C)**, whose roof terrace (y = 24) is the one high perch both teams fight over.
- **Middle - "The Souk"** (z -16..16): a short split street around a tea house, into a walled market plaza
  with a well and two closed stalls that cut the long lines.
- **South - "The Dry Canal"** (z 40..86): a canal at y = -9 with a stone bridge and underpass at x = 0, a
  boat-house cellar into it, and a raised colonnade walkway (y = 6) along its south bank.

Fantasy: a quick-cutting raid through a living village - vault through ruined walls, shoot a brick wall
open to make your own window, drop into the canal to flank under the bridge. Warm late-afternoon light
(ClockTime ~16.5 [G]), long shadows from the west so each team sees a different light direction.

## 2. Plan (1 char = 4 studs in x, 6 studs in z; row 0 = z -90, col 32 = x 0)

```
#################################################################   z -90
#........1111..22222..33333..DDDDDDD..33333..22222..1111........#
#........1111==22222==33333==DDDDDDD==33333==22222==1111........#   == plank bridges y12
#........1111..22222..33333..DDOOODD..33333..22222..1111........#
#........1111..2bbb2..3xxx3..DDOOODD..3xxx3..2bbb2..1111........#
#.....................l......+DOOOD+......l.....................#   north street
#............................bDOOODb............................#
#.............hhhh...........DDDDDDD...........hhhh.............#
#........CCCCC.....CCCCCAAAAAAAAAAAAAAAAACCCCC.....CCCCC........#
#........CCCCC.....CCCCCAAAAAAAAAAAAAAAAACCCCC.....CCCCC........#
#........CCCCC.....CCCCCAAAAAAAAAAAAAAAAACCCCC.....CCCCC........#
#SSS+SSS.CCCCC.....CCCCC|...............|CCCCC.....CCCCC.SSS+SSS#
#.*....S.CxxxC.....CCCCC+......kkk......+CCCCC.....CxxxC.S....*.#
#...*..S.......TTTT.....+......kkk......+.....TTTT.......S..*...#   gate street
#.*..*S+.......xTTT.....b..l...www...l..b.....TTTx.......+S*..*.#   z 0
#.....S+.......xTTT.....b..l...www...l..b.....TTTx.......+S.....#
#...*..S.......TTTT.....+......kkk......+.....TTTT.......S..*...#
#.*....S.CbbbC.....CCCCC+......kkk......+CCCCC.....CbbbC.S....*.#
#......S.CCCCC.....CCCCC|...............|CCCCC.....CCCCC.S......#
#SSS+SSS.CCCCC.....CCCCCAAAAAAAAAAAAAAAAACCCCC.....CCCCC.SSS+SSS#
#........CCCCC.....CCCCCAAAAAAAAAAAAAAAAACCCCC.....CCCCC........#
#........CCCCChhhh.CCCCCAAAAAAAAAAAAAAAAACCCCC.hhhhCCCCC........#
#...................BBBB..^^^^^...^^^^^..BBBB...................#   canal street / bridge square
#.........YYYYYY....BBBB....l.......l....BBBB....YYYYYY.........#
#.........YYYYYY.......~~~~~~~~===~~~~~~~~.......YYYYYY.........#
#.........YYYYYY.......~~~~~l~~===~~l~~~~~.......YYYYYY.........#
#..^^^~~^^^^~~x~~~~~~~~~~~.....===.....~~~~~~~~~~~x~~^^^^~~^^^..#   canal y -9
#..^^^~~~~~~~~x~~~~~~~~~~~.h.l.QQQ.l.h.~~~~~~~~~~~x~~~~~~~~^^^..#
#....^^WWWWWWWWWWWWWW^^^...h...QQQ...h...^^^WWWWWWWWWWWWWW^^....#   walkway y6
#################################################################   z +90
```
Legend: `#` perimeter wall (16 tall) | `S` spawn courtyard wall (14 tall), `+` door/gate | `1 2 3` north-row
houses N1-N3 | `D` Dome Hall (C), `O` its stair core | `A` arcades A_N / A_S (C) | `C` connector houses C1-C4 |
`T` tea house | `B` boat house (cellar) | `Y` dyer's house | `|` plaza wall | `k` closed stalls | `w` well |
`~` canal (y -9) | `=` plank (y 12) or stone bridge (x 0) | `W` raised walkway (y 6) | `^` ramp/stairs |
`Q` shrine (C) | `b` Breakable | `h` Heavy | `x` Broken | `l` Low | `*` spawn point.

## 3. Structures - west half + centerpieces

Conventions: houses are wall shells, 1.5 thick, 12 per story. Openings are (side, offset, width, kind),
offset measured to the opening's centre from the side's west end (N/S sides) or north end (W/E sides).
Doors are 6 x 9 pointed arches; windows are 4 wide, sill 3, top 7 [G]. A Breakable (9 tall) set in a wall
gets a 3-stud lintel above it. "@12" = opening on the second floor. Terrace = walkable roof with a 3-tall
parapet; "flat parapet" = roof players cannot reach.

| id | type | x0,z0,x1,z1 | floor y | floors | roof | openings |
|---|---|---|---|---|---|---|
| PER | wall | ring at x=+-130, z=+-88, 4 thick | 0 | - | - | none (16 tall) |
| S0 | wall (spawn courtyard) | -128,-24,-100,24 | 0 | - | open | N(14,6,door) E(24,6,door) S(14,6,door); walls 14 tall |
| S0b | wall (spawn baffle) | -104,-5,-104,5 | 0 | - | - | solid, 9 tall: hides spawn from the E gate line |
| N1 | house | -96,-86,-78,-62 | 0 | 1 | terrace y12 | S(9,6,door) S(15,4,window) E(14,6,door) |
| N2 | house (tower) | -70,-86,-50,-62 | 0,12 | 2 | flat parapet y24 | S(10,14,breakable B2) W(20,6,door) E(20,6,door) W(14,6,door@12) E(14,6,door@12) S(5,4,window@12) S(15,4,window@12) |
| N3 | house | -42,-86,-24,-62 | 0 | 1 | terrace y12 | S(9,16,broken K2) W(14,6,door) E(14,6,door) |
| D (C) | house (Dome Hall) | -14,-86,14,-40 | 0,12 | 2 | terrace y24 + dome r9 at (0,-70) | W(28,6,door) E(28,6,door) W(14,6,door@12) E(14,6,door@12) W(36,14,breakable B4@12) E(same, east B4) S(6,6,door) S(22,6,door) S(6,6,door@12) S(22,6,door@12) |
| D-core (C) | stair core | -4,-79,4,-53 | 0 | 2 | roof hatch y24 | S(4,6,door) W(13,6,door@12) E(13,6,door@12); solid otherwise - blocks the W-E hall line |
| P1,P2,P3 | bridge (plank) | -78,-74,-70,-70 / -50,-74,-42,-70 / -24,-74,-14,-70 | 12 | - | - | 4 wide, 1 thick, no rail |
| C1 | house | -96,-46,-76,-16 | 0 | 1 | flat parapet | N(10,6,door) S(10,16,broken K1) E(15,6,door) |
| C2 | house | -56,-46,-34,-16 | 0 | 1 | terrace y12 (joins A_N roof) | N(9,6,door) W(15,6,door) S(11,6,door) |
| A_N (C) | house (north arcade) | -34,-40,34,-26 | 0 | 1 | terrace y12 | S(9,6,door) S(24,6,door) S(44,6,door) S(59,6,door) N(6,6,door) N(62,6,door) |
| T | house (tea house) | -70,-8,-56,8 | 0 | 1 | terrace y12 | W(8,16,broken K4 = whole W wall) E(3,6,door) |
| PW | wall (plaza west) | -34,-16,-34,16 | 0 | - | 9 tall | W(3,6,door) W(16,14,breakable B1) W(29,6,door) |
| PZ (C) | plaza | -34,-26,34,26 | 0 | - | open | well: ring r5 outer, 1 thick, 3.4 tall at (0,0) |
| ST1/ST2 (C) | stall | -4,-18,4,-8 / -4,8,4,18 | 0 | - | awning to 9 | solid booth 7 tall on N/S/E/W except a 4-wide counter facing the well |
| C3 | house | -96,16,-76,40 | 0 | 1 | flat parapet | N(10,14,breakable B3) E(6,6,door) S(10,6,door) |
| C4 | house | -56,16,-34,40 | 0 | 1 | terrace y12 (joins A_S roof) | N(11,6,door) W(12,6,door) S(3,6,door) |
| A_S (C) | house (south arcade) | -34,26,34,40 | 0 | 1 | terrace y12 | N(9,6,door) N(24,6,door) N(44,6,door) N(59,6,door) S(34,6,door = central passage to bridge) |
| BH | house (boat house) | -50,40,-34,54 | -9,0 | 1 + cellar | flat parapet | W(4,6,door) E(10,6,door) S(13,6,door @ y-9 into canal bend) |
| S1 | house (dyer's) | -90,52,-66,66 | 0 | 1 | terrace y12 | N(12,6,door) E(7,6,door) S(18,6,door = 9-stud drop into canal) S(6,4,window) |
| CW | canal | -104,66,-40,78 | -9 | - | open | vertical banks to y 0 |
| CB | canal (bend) | -40,54,-28,78 | -9 | - | open | joins CW and CC |
| CC (C) | canal (centre) | -28,54,28,66 | -9 | - | open | passes under BR |
| BR (C) | bridge | -6,52,6,68 | deck top 0 | - | - | deck 2 thick (7 clear underneath); 3-tall parapets on x=+-6 edges |
| W1 | walkway (colonnade) | -100,78,-44,86 | top 6 | - | - | solid; 3-tall parapet on N (canal) edge |
| SH (C) | house (shrine) | -6,74,6,84 | 0 | 1 | dome r5, not walkable | W(5,6,door) E(5,6,door) N(6,6,door) |

**Stairs** (STW = switchback module, 8 wide x 13 long: two 3.5-wide flights of rise 6 / run 9.6 + 3.5 landing):

| id | kind | footprint | start (bottom) | first-flight dir | rise |
|---|---|---|---|---|---|
| ST-N1 | STW | x -94..-86, z -80..-67 | (-92,-67) y0 | -Z | 0->12 roof hatch |
| ST-N2 | STW | x -60..-52, z -84..-71 | (-58,-71) y0 | -Z | 0->12 |
| ST-N3 | STW | x -34..-26, z -84..-71 | (-32,-71) y0 | -Z | 0->12 roof hatch |
| ST-D (C) | 2x STW in core | x -4..4, z -66..-53 then z -79..-66 | (-2,-53) y0 | -Z | 0->12, then 12->24 roof hatch at z -78 |
| ST-C2 | STW | x -44..-36, z -44..-31 | (-42,-31) y0 | -Z | 0->12 roof hatch |
| ST-C4 | STW | x -44..-36, z 24..37 | (-42,24) y0 | +Z | 0->12 roof hatch |
| ST-T | STW | x -68..-60, z -7..6 | (-66,6) y0 | -Z | 0->12 roof hatch |
| ST-S1 | STW (along X) | x -88..-75, z 54..62 | (-75,56) y0 | -X | 0->12 roof hatch |
| ST-BH | STW (along X, flights 4.5 rise / 7.2 run) | x -46..-35.3, z 46..53 | (-46,48) y0 | +X | 0->-9 cellar |
| ES-AS (C) | straight ramp, 4 wide, against A_S south wall | x -26..-6.8, z 40..44 | (-26,42) y0 | +X | 0->12 (east copy mirrored) |
| R1 | straight ramp, 12 wide | x -118.4..-104, z 66..78 | (-118.4,72) y0 | +X | 0->-9 |
| R2 | straight ramp, 4 wide, inside CW on its north wall | x -96..-81.6, z 66..70 | (-96,68) y0 | +X | 0->-9 |
| W1a | straight ramp, 8 wide | x -109.6..-100, z 78..86 | (-109.6,82) y0 | +X | 0->6 |
| W1b | straight ramp, 8 wide | x -44..-34.4, z 78..86 | (-34.4,82) y0 | -X | 0->6 |

## 4. Features - west half (east = same kind, -x, same z, y, yaw)

**Implementer note:** `wallBase` puts a wall on the *lowest* of three floor samples, raycast from above.
B4 (y 12, inside the Dome Hall) and K3 (y -9, in the canal) need the explicit `y`; a raycast from 60 would
land B4 on the dome roof. Pass `y` through and skip the raycast when it is set.

| id | kind | x | z | y | yaw | reason |
|---|---|---|---|---|---|---|
| B1 | Breakable | -34 | 0 | 0 | 90 | Middle of the plaza west wall. Shooting it open lets the tea-house roof and street see the well; it regrows in 40 s |
| B2 | Breakable | -60 | -62 | 0 | 0 | N2 ground-floor street wall. Make a window from the street into the tower base to clear it before going up |
| B3 | Breakable | -86 | 16 | 0 | 0 | C3 north wall. Opens a south-fork shot into C3 and a short mid-to-canal-street cut |
| B4 | Breakable | -14 | -50 | 12 | 90 | Dome Hall upper west wall. North-rooftop players can open the Dome's second floor without using the plank door |
| H1 | Heavy | -66 | -46 | 0 | 0 | Courtyard wall across Rope Alley's north mouth (3-wide gaps each side). Breaks the north-street-to-alley line; only a .50 opens it |
| H2 | Heavy | -68 | 40 | 0 | 0 | Courtyard wall across the south alley mouth, offset west (1 / 5 gaps). Stops the x~-74 north-south line at 126 studs |
| H3 | Heavy | -22 | 76 | 0 | 90 | Shrine-garden wall. Hides the W1 ramp landing from the bridge's south end, so the walkway flank arrives unseen |
| K1 | Broken | -86 | -16 | 0 | 0 | C1 south wall. A slow vault entry from gate street to the north street |
| K2 | Broken | -33 | -62 | 0 | 0 | N3 street wall. Vault into N3 (and its roof stair) without using the side doors |
| K3 | Broken | -72 | 72 | -9 | 90 | Ruined sluice across the canal (top y -1). Cuts the canal's straight line to a 6 x 5 notch |
| K4 | Broken | -70 | 0 | 0 | 90 | Tea-house west wall. A vault-through line from the spawn gate into the tea house; the S0b baffle stops it seeing into spawn |
| L1 | Low | -20 | 0 | 0 | 90 | Plaza cover between the B1 breach and the well, facing east |
| L2 | Low | -40 | -54 | 0 | 90 | North-street cover facing the Dome Hall's west door |
| L3 | Low | -16 | 60 | -9 | 90 | Canal-floor cover across CC, facing the underpass |
| L4 | Low | -16 | 50 | 0 | 0 | Bridge-square cover from A_S rooftop and bridge fire |
| L5 | Low | -14 | 79 | 0 | 90 | Shrine-garden cover west of the shrine, facing the east garden |
| L6 | Low | -114 | -38 | 0 | 0 | Cover outside the spawn's north gate, for leaving under fire |

Per half: 6 Low, 4 Broken, 4 Breakable, 3 Heavy.

## 5. Spawns

West team (y 0, inside S0): (-122,-14) (-122,0) (-122,14) (-112,-8) (-112,8) (-110,0).
East team: same with +x. Spawn protection faces **+X for west / -X for east** (look vector (+-1,0,0)).
Protection volume [G]: the S0 interior, 3 s or until the player fires. The 14-tall walls hide spawns from the
Tea roof (eye 17.5) and the Dome roof (eye 29.5). Re-check this in playtest.

## 6. Sightlines, perches, rotations

Longest lines (ground level), all under 140:
| line | from -> to | length | what breaks it |
|---|---|---|---|
| N-S alley, x~-74.5 | north edge z -86 -> H2 z 40 | **126** | H1 gap / H2 offset; if too strong, move H1 to x -68 as well |
| North street, z~-54 | x -128 -> Dome west wall x -14 | 114 | D core blocks the hall; no W-E line through the Dome |
| Gate-street forks, z~+-12 | x -100 -> stall at x -4 | 96 | ST1/ST2 |
| Plaza diagonal via well | west gate (-34,-13) -> east gate (34,13) | 73 (~110 including the forks) [G] | well is low on purpose; the stalls and L1 give cover |
| Canal CW, z 72 | R1 top x -118 -> bend x -40 | 78 | K3 notch, bend |
| Walkway W1, z 82 | x -110 -> -34 | 76 | shrine blocks the far side |
| Elevated: Dome roof (y24) | -> bridge square ~92, -> north street ends ~114 | - | parapet 3.5; single core entrance = counterplay |

Sniper perches: **Dome roof y24 (C)**, the contested power spot. Its only entry is the core hatch, so an
SMG or knife can pinch a sniper there. **N1 terrace y12**, the home perch down the north street and the
plank chain. **Tea roof y12**, which sees heads in the plaza past x -25 over the 9-tall wall and is exposed to
the Dome roof and A_N roof. **A_N / A_S roofs y12 (C)**, which control the plaza and bridge. **S1 roof and W1
walkway**, which watch over the canal.

Timings at 16 studs/s (sprint x 0.67) [G - path lengths measured on the plan]:
| route | path | studs | s |
|---|---|---|---|
| Spawn -> plaza centre | E gate, fork, plaza gate | ~118 | **7.4** |
| Spawn -> Dome west door | N gate, north street | ~143 | 8.9 |
| Spawn -> bridge (ground) | S gate, canal street, BH, bridge square | ~151 | 9.4 |
| Spawn -> underpass (canal) | R1, CW, bend | ~178 | 11.1 |
| North <-> mid | Rope Alley / C1 vault / C2 | ~42 | 2.6 |
| Mid <-> south | south alley / C3 / C4 | ~34 | 2.1 |
| Plaza <-> bridge | A_S central passage | ~38 | 2.4 |
| Plaza <-> Dome upper | A_N, D south door, core | ~30 + stair | ~3.5 |
| Rooftop chain N1 -> Dome @12 | ST-N1, P1, N2 @12, P2, N3 roof, P3 | ~95 + stair | ~7 |
| Canal <-> ground (centre) | BH cellar stair | ~25 | ~2 |

The middle is the fast lane, about 7 s. The flanks take 9-11 s but end at the centrepieces (Dome, bridge).
The centre fight rotates through A_N (north) and the A_S passage (south) in 2-3 s.

## 7. Prop clusters (west; mirror and re-dress east)

Cover props (>3 tall) collide; awnings and cloth are CanCollide false and CanQuery false, so bullets pass.
| cluster | position(s) (x,z,y) | contents |
|---|---|---|
| Caravan camp | (-122,-20) (-122,20) (-106,-18) | tents along the walls, two carts, camel saddles, rugs - keep the spawn points clear |
| North yard palms | (-112,-70) (-118,-56) (-106,-80) | 3 palms, crate stack 2 x 4 x 4 at (-106,-80) |
| North street | (-80,-48) (-60,-60, y 8) (-30,-50) | barrel trio; cloth awning over N2 front; water jars |
| Rope Alley | (-66,-30) (-62,-22) | drying rugs on lines at y 9; two crates (3 tall) |
| Gate street | (-84,-12) (-48,12) (-90,10) | market cart, palm in a planter, sacks |
| Plaza | (-20,-18) (-20,18) (0,+-13 awnings) (-28,-4) | 2 palms in 2-tall planters, striped stall awnings, spice sacks, lanterns on strings |
| Bridge square | (-24,48) (-30,44) | barrels, rope coils, an upturned boat (3 tall) |
| Canal floor | (-60,74,-9) (-90,72,-9) (-20,62,-9) | wrecked felucca (4 tall cover), crates, sand drifts |
| Shrine garden | (-24,84) (-10,70) (-18,68) | 2 palms, urns, prayer mats |
| W1 walkway | along z 85, x -96..-48 every 12 | clay pots against the south wall (not on the parapet) |

## 8. Playtest acceptance criteria

1. All three lanes are walkable end to end on both halves. No geometry snags on stairs, ramps (1:1.6),
   planks or vault notches. Vault works through every Broken wall and over every Low wall.
2. Spawn to plaza centre takes 6-8 s walking (stopwatch, 3 runs per team). Flanks to centrepiece take 8-11 s.
3. No unbroken ground-level line over 140 studs. Check the x~-74.5 alley line and the north street with an
   8x scope from both ends.
4. From any spot an enemy can reach outside S0, no spawn point is visible. That includes the Tea roof, the
   Dome roof and through the K4 notch.
5. Every Breakable carves from both sides and regrows in 40 s. Heavy walls take only .50 cal damage. B4
   sits at y 12 inside the Dome, not on the roof.
6. Each team can reach the Dome roof, the bridge and the plaza well equally fast (within 0.5 s).
7. Rotations between lanes take 2-4 s at each listed link. No lane is a dead end without an exit.
8. Over 5 TDM rounds, kills are spread across lanes (no lane over 50%) and no spot gives more than 25% of a
   player's kills. The Dome roof is the most likely to fail this; if it does, shrink the parapet or add a
   second core hatch.
9. The map reads at a glance: each team can name its side from its light direction and decoration, and the
   minimap and callouts use the names above (Rope Alley, Tea House, Dome, Souk, Bridge, Canal, Walkway).
