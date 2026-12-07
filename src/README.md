# FPS test range (Rojo-ready)

A first-person test range for Roblox: four guns, iron sights, an attachment menu and target dummies.

## Load it
- **Rojo:** `rojo serve` in the repo root (uses `default.project.json`), then connect from the Rojo Studio plugin.
- **By hand:** create the instances below in Studio and paste each file's contents in.

| File | Studio instance |
|---|---|
| `ReplicatedStorage/FPS/*.lua` | ModuleScripts in a Folder `ReplicatedStorage.FPS` |
| `ServerScriptService/FPSServer/init.server.lua` | Script `ServerScriptService.FPSServer` |
| `ServerScriptService/FPSServer/RangeBuilder.lua`, `Dummies.lua` | ModuleScripts inside `FPSServer` |
| `StarterPlayerScripts/FPSClient.client.lua` | LocalScript in `StarterPlayer.StarterPlayerScripts` |

The server builds the range and the dummies on start if they aren't in the place.

## Controls
1-4 switch gun · right-click aim · R reload · T attachment menu · Shift sprint

## Where things live
- `GunSpec.lua`: gun and attachment shapes, designed in Blender (scene `FPS_Guns`) and built from parts in Studio.
- `WeaponData.lua`: every damage, fire rate, recoil and attachment number. All are first guesses.
- `Ballistics.lua`: bullet drop and wall penetration, shared by client and server.
- `FPSServer`: hit checks and damage happen here. The client never sends a damage number.

## Ideas borrowed from the C++ repos
- **JoltPhysics:** impulse-at-point knockback, swing-twist limited ragdoll joints, spring hold for standing dummies.
- **Effekseer:** effects are node lists (light, petals, core, particle bursts, bullet holes) with lifetimes.
- **recastnavigation:** the moving dummy walks with PathfindingService (Roblox's Recast/Detour navmesh).
- **godot_voxel:** the breakable wall is a voxel grid that bullets carve and that regrows.
