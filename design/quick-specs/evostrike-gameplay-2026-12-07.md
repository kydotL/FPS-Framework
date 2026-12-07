# Quick Design Spec: Evostrike gameplay port

**Type**: Addition (guns, knife, movement)
**System**: Weapons, knife, character movement
**GDD Reference**: none (no GDD for this Roblox game yet; the request in the project thread is the design record)
**Date**: 2026-12-07
**Source**: kydotL/Evostrike (GPL-2). Rules and techniques are re-implemented in our own code;
no Evostrike source is copied, so the game is not bound by its licence.

## Change Summary

Replace the test-range gun, knife and movement feel with Evostrike's Counter-Strike-style rules:
spray patterns, movement inaccuracy with counter-strafing, Source-engine acceleration, weapon
speed penalties, two knife attacks and per-stud damage falloff. Make jumping very low so cover is
vaulted, not jumped.

## Kept as is

Vaulting and mantling, breakable walls and .50 cal-only walls, attachments and the T menu,
server-side hit checks, the M map menu, crouch, prone and lean, sprint (Evostrike has a walk key
instead; sprint stays because the game already uses it).

## New Rules

1. **Spray pattern.** Each gun has keyframes `{bullet, side, up}` (degrees). Bullet *n* of a burst is
   offset by `pattern[n] * recoilScale`. The camera shows `camFollow` of that offset; the rest puts
   the bullet above or beside the crosshair. Stop firing for `recoilReset` seconds and the burst
   starts again at bullet 1. The camera drifts back to where it was after a burst.
   The server counts bullets itself and applies the bullet part. The client never sends it.
2. **Accuracy.** Cone = old hip or ADS cone (a floor) + state inaccuracy * `spreadScale`
   (* `adsAccuracyMult` when aiming). State: first bullet, spraying, crouched spray, walking
   (speed > `counterStrafeSpeed`), running (speed >= `runSpeed`), plus a jump penalty in the air.
   The server reads speed, air and stance from the character itself.
3. **Damage.** `damage - (distance - falloffStart) * falloffPerStud`, never below `falloffMin`.
   Then head x `headMult`, legs x `legMult`, and x `wallbangMult` for each wall passed through.
4. **Movement.** Source friction and acceleration (`groundAccelerate`, `friction`, `stopSpeed`)
   decide horizontal velocity; the Humanoid still handles collisions, steps, jumps and vaults.
   Air control is mild and capped (`airMaxSpeed`), so bunny hopping can't build speed. Landing
   slows you briefly. Top speed = `runSpeed` + the gun's `moveSpeed` (+ sprint, x ADS, x stance).
5. **Jump.** `JumpHeight = jumpHeight` (1.6 studs, Roblox default 7.2). Found in play-testing: the
   Humanoid's floor sensor reaches past its body, so at the top of even a 1.6-stud jump it stood
   the player on a 2.6-stud barrier. So during a jump, anything taller than take-off height +
   `jumpHeight` + `jumpClearance` pushes the player `ledgeKeepAway` studs back. "In the air" is a
   ground raycast, because the Humanoid reports "landed" near the top of a low jump.
6. **Hitscan and wallbang (2026-12-07, second pass).** Bullets are instant and straight, like
   Evostrike (`Feel.hitscan`). Each wall averages the damage kept with the wall's material value
   (`Feel.wallbangMaterials`, Evostrike's table); a part's `Bangable` attribute overrides it.
7. **Viewmodel recoil.** Gun-model kicks grow by `viewKickGrowth` per bullet during a spray, up
   to `viewKickMax`, and reset on the next burst (Evostrike's viewmodel springs). Our own
   `ViewSpring` replaces FPS-Framework's SpringModule; the old FPS-Framework files are deleted.
8. **Knife.** Light slash (left click or F tap) and heavy stab (right click with the knife out),
   each with its own damage, backstab damage, timing and server rate limit. Head hits x `headMult`.

## Tuning Knobs (all guesses, `WeaponData.Feel`, `WeaponData.Weapons`, `MoveData`)

| Knob | Default | Range | Rationale |
|---|---|---|---|
| recoilScale | 0.7 | 0.5–1.0 | Kenneth: more than before, less than Evostrike (1.0) |
| spreadScale | 0.6 | 0.4–1.0 | same |
| adsAccuracyMult | 0.5 | 0.3–1 | the game has ADS; Evostrike doesn't |
| counterStrafeSpeed | 7 | 3–9 | Evostrike's value |
| wallbangMaterials | Evostrike's table | 0–1 each | LightMetal 0.7, HeavyMetal 0.4, LightWood 0.85, HeavyWood 0.5 |
| viewKickGrowth / viewKickMax | 0.12 / 1.8 | 0–0.3 / 1–3 | guess |
| jumpHeight | 1.6 | 1.2–2.5 | steps only; vaultMin is 1.2 |
| runSpeed | 18.5 | 16–22 | Evostrike 21.5 minus a typical gun penalty |
| airMaxSpeed | 24 | 20–36.5 | Evostrike 36.5 allows bunny hopping |
| AR headMult | 4 | 3–5 | one-tap headshots, like Evostrike's AK |

## Acceptance Criteria (play-tested 2026-12-07, place version 19)

- [x] Unit tests: 25/25 pass in Studio.
- [x] Movement: 0 to 17.3 studs/s in ~0.15 s, stops in ~0.2 s; jump rises 1.7 studs.
- [x] Seven jumps into the range's 2.6-stud barrier: never got over. Space at it still vaults.
- [x] Jump onto a 1.3-stud box works; walking up 0.8-stud stairs works without jumping.
- [x] Crosshair gap: 35 px standing, 128 px walking, 117 px in the air.
- [x] Server: rifle headshot one-taps a dummy; knife heavy front 55, light backstab 80, heavy backstab kills.
- [x] Sniper still breaks the .50 cal wall; the rifle doesn't.
- [ ] Holding fire with the AR climbs up, then swings left and right; a pause of 0.45 s resets it.
- [ ] Shooting while walking misses a lot; stopping or counter-strafing makes the first shot accurate.
- [ ] Jumping can't get on top of the range's cover walls; Space at them still vaults.
- [ ] Knife: left click slashes, right click stabs; a stab in the back kills.
- [ ] Server still decides every hit; .50 cal walls still only break to the sniper.
- [ ] `tests/unit/gunfeel/GunFeel.spec.lua` passes in Studio.

## GDD Update Required?

No GDD exists. If one is written later, this spec is its starting point for weapons and movement.
