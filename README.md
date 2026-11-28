# Paper, Plastic, Pew!

A single-player twin-stick survival shooter set in a procedural world with **Paper** and **Plastic** visual dimensions.

> **Status:** Playable vertical slice on desktop. Six dimensions (Anime / Manga, Cartoon / Comic, Clay / Plasticine, Plastic Blocks, Pixel Art, Stickman) — each with its own shapes, shaders, animation, music and HUD theme — and three camera views. Not yet played on a phone; Android and iOS builds are produced with `make android-release` (signed APK) and `make ipa`; desktop with `make dmg` and `make exe`.

## Run

Install Godot 4.6.3 and run from the repository root:

```sh
make run      # desktop: WASD or arrows to move, mouse to aim and fire, Space to dash, Esc to pause
make touch    # same, with the dual touch sticks visible
make check    # headless gameplay checks
make help     # every target, including exports and captures
```

A gamepad works as a twin stick: left stick moves, right stick aims and fires.

## Build

```sh
make android          # builds/android/paper-plastic-pew-v<version>-<versionCode>-debug.apk
make android-release  # same name ending in -release.apk; signed with keys/release.properties
make install-android  # install the debug APK on a connected device
make ipa              # builds/ios/paper-plastic-pew-v<version>-<build>-release.ipa (team from keys/ios.properties)
make ios | macos | windows | linux
```

The version name and code come from the `Android` preset in `game/export_presets.cfg` (`make version` prints them). Prerequisites, signing and output paths are in `docs/BUILDING.md`.

The Godot project lives in `game/`. `docs/ARCHITECTURE.md` explains the structure, `docs/BUILDING.md` how to export each platform, and `docs/DIMENSION_PACKS.md` how to add a dimension. Third-party audio and fonts are listed in `CREDITS.txt`.

## Why Paper, Plastic, Pew!?

The core hook of **Paper, Plastic, Pew!** is visual and tactile variety. Instead of locking the entire game into one art direction, every dimension transforms how the world looks **and** how characters move—combining 2D-styled art inside 3D arenas, custom lighting, and distinct animation languages while keeping tight, responsive twin-stick controls across mobile and desktop.

## Visual & Animation Dimensions

Built around a modular **Dimension Pack** architecture so new styles can be added over time:

### Core Dimensions (v1)
1. **Anime / Manga** *(Paper)*
   - **Look:** Cel-shading, crisp ink outlines, speed lines, and stylized 2D-in-3D VFX.
   - **Animation:** Snappy pose-to-pose timing, dramatic dash/recoil poses, and impact frames.
2. **Cartoon / Comic** *(Paper)*
   - **Look:** Bold outlines, saturated comic palettes, halftone textures, and expressive 2D-in-3D staging.
   - **Animation:** Classic squash-and-stretch rubber-hose motion, bouncy exaggeration, and comic slapstick energy.
3. **Clay / Plasticine** *(Plastic)*
   - **Look:** Matte hand-sculpted clay materials with tactile surface imperfections.
   - **Animation:** Subtle stop-motion stepped-frame character motion over smooth 60+ fps gameplay.

### Planned / Expanding Roster
4. **Paper Cutout** *(Paper)* — Flat, layered paper-puppet characters and props with rigid pivoting limbs and snappy stepped movement.
5. **Papercraft / Origami** *(Paper)* — Folded paper and cardstock cutouts in 3D space with crisp creases and soft diorama shadows.
6. **Cardboard** *(Paper)* — DIY cardboard-box arenas, tape seams, and marker-drawn details.
7. **Plastic Blocks** *(Plastic)* — Interlocking toy-brick worlds with snap-together geometry and breakable pieces.

## Core Gameplay

Pick a dimension and difficulty, then survive as many waves as you can in a generated, unbounded map. Every fifth wave brings a boss. The first boss is **The Warden**.

Defeated enemies drop souls. Standard enemies drop 1, tanks drop 3, and The Warden drops 8. When you collect enough, the fight pauses and you choose one card for your blaster.

| Card | Effect |
| --- | --- |
| Bigger Shots | Increases projectile size and hit area. |
| Rapid Fire | Increases shots per second. |
| Spread Shot | Fires two, then three projectiles in a fan. |

Each choice raises the next soul target, and extra souls carry over. Upgrades reset each run.

## Platforms & Language

- **Platforms:** Android, iOS, and PC/Desktop
- **Language:** English
