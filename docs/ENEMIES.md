# Survival enemies

Every run starts with Grunts. New regular enemy types appear on their debut wave and join the procedural roster afterward. The director spends each wave's budget on enemies of different costs. Wave 1 starts with four Grunts. Through wave 18, the damage multiplier rises from 0.70 to 1.35 and the spawn interval drops from 0.55 to 0.30 seconds. Regular enemy volleys become more accurate over the same span. Enemy health and wave budgets keep growing beyond that point. Boss waves spend half their regular enemy budget on supporting enemies. Reinforcements also count toward the 28-hostile limit, and a wave ends once its queue and living hostile count are both empty.

## Regular enemies

| Enemy | Debut | Soul value | Behavior and counterplay |
| --- | ---: | ---: | --- |
| Grunt | 1 | 1 | Keeps medium range and fires single shots. Close in or keep moving sideways. |
| Runner | 2 | 1 | Chases directly and attacks on contact. Keep an exit open. |
| Pouncer | 2 | 1 | Marks a lane, then rushes along the original direction. Step across the lane as it winds up. |
| Fusebug | 3 | 1 | Lights a short fuse when close and marks its blast radius. Destroy it before detonation or leave the circle. An explosion consumes the Fusebug and its soul. |
| Tank | 4 | 3 | Trades speed for health and fires a broad scatter shot. Engage at range or use cover. |
| Lobber | 4 | 1 | Marks an impact circle slightly ahead of the player's movement. Change direction after the circle appears. A launched strike survives its sender. |
| Bulwark | 6 | 3 | Its shield absorbs 72% of frontal direct projectile damage. Shoot from the side or rear, or use burns, companions, and area effects. |
| Needle Eye | 7 | 2 | Locks a narrow line for nearly a second before firing a fast precision shot. Leave the marked line or break it with cover. |
| Mender | 8 | 2 | Moves toward wounded allies and restores up to 18 health to nearby allies in range and sight. Menders skip bosses and other Menders. Focus the healer to stop the pulse. |
| Splitter | 9 | 2 | Releases two Runners on death if the hostile limit has room. Both count toward wave completion and drop their own souls when defeated. |
| Siphon | 11 | 2 plus stolen souls | Pursues loose souls and stores any it reaches. Its death at the player's hands returns the full stored value in one larger soul. |
| Ricochet | 12 | 2 | Circles while looking for a bank shot. Its projectiles reflect once off world geometry. Keep moving around cover so you can see the reflected path. |

## Bosses

A boss starts every fifth wave. The Warden starts wave 5, The Foldsmith starts wave 10, and the two alternate afterward. Both drop a soul worth 8.

- **The Warden** rushes the player, calls Runners, and emits radial projectile bursts. Its low-health phase increases the pressure.
- **The Foldsmith** marks two side strikes followed by a center strike, fires a five-shot fan of reflecting projectiles, and summons a Bulwark and Fusebugs. When it drops below half health it cycles through its attacks faster.

## Implementation

- [Enemy data](../game/core/data/enemies.json) defines health, wave debuts, spawn costs, rewards and appearance keys. [Director](../game/core/director.gd) selects wave rosters and counts reinforcements.
- [EnemyTactics](../game/core/enemy_tactics.gd) handles special behavior. [ThreatZone](../game/core/threat_zone.gd) draws and resolves delayed area strikes. Attacks and warnings pause with the fight.
- [EnemyBadges](../game/core/enemy_badges.gd) adds silhouettes such as the Bulwark shield, Mender cross, Splitter pods and Foldsmith crest. The active dimension supplies the material and animation through the shared rig.

Use `make check` to verify wave debuts, boss order, the Splitter's wave accounting, soul recovery, healing, shielding, delayed damage, and projectile reflection. Preview the full roster with `make capture CAPTURE_NAME=enemies-early CAPTURE_ARGS=--capture-enemies=early` and repeat for `late`.
