# CrashRagdoll (unfinished)

A Roblox game about crashing cars. Drive into traffic, fly out of the car and see how many bones you broke.
Works on PC and mobile.

> **This project is unfinished.** You can play full runs, but there's only one course and no shop or upgrades yet.

**[Play it on Roblox](https://www.roblox.com/games/107957664714254/Ragdoll-Vehicle)**

| | |
| --- | --- |
| ![Crashing into traffic](media/crash.gif) | ![Breaking 90 bones in one run](media/combo.gif) |
| ![X-ray of the broken bones](media/results.gif) | ![Picking a course](media/courses.gif) |

## What works so far

- Car physics made from scratch, with dents and parts that fall off
- Ragdoll you can steer in the air
- Every hit breaks real bones, shown in an X-ray at the end
- Traffic that dodges crashes, and walls and glass that break
- Saved records for each course

## Not done yet

- More courses
- Cash, shop and upgrades
- Final look for the in-game HUD
- Mobile polish

## Code

Written in Luau with Rojo. The UI is React, and player data is saved with ProfileStore.

- `src/server`: server services (runs, vehicles, data)
- `src/replicatedstorage/Client`: controllers and UI
- `src/replicatedstorage/Shared`: configs and code both sides use
- `art`: Python scripts that build the maps, cars and icons
- `tests`: unit tests

Good files to start with:
[CarPhysics](src/replicatedstorage/Client/Controllers/Game/Vehicle/Helpers/CarPhysics.luau),
[RagdollController](src/replicatedstorage/Client/Controllers/Player/Ragdoll/RagdollController.luau) and
[CourseService](src/server/Server/Services/Game/Course/CourseService.luau).

## Setup

With [Rokit](https://github.com/rojo-rbx/rokit) installed:

```sh
rokit install
wally install
rojo serve
```

The map and models are in the Roblox place, not in this repo, so use the link above to play.
