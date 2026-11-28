# Arsenal and run progression

Each run starts with the blaster. Its base shot deals 12 damage at 5 shots per second, travels at 30 m/s, and has a range of 30 m. The player chooses a dimension at the start of the run. Card ranks, companions, status effects, and remaining soul progress reset on restart.

## Soul drafts and limits

Regular enemies drop souls worth 1 to 3. Boss souls are worth 8. A defeated Siphon also returns any souls it stole. The [enemy roster](ENEMIES.md) lists each reward. A soul lasts 30 seconds of combat. Damage from a burn, arc, familiar, blade, or fusion credits the kill to the player.

The first pick costs 4 souls. Each subsequent pick costs 3 more than the previous one. The twentieth costs 61, and a full build takes 650 souls. Extra souls carry over. If the balance covers another pick, the next draft opens before combat resumes.

- **20 picks per run.** Every rank and fusion costs one pick. Once the build is complete, enemies stop dropping souls and waves continue.
- **3 different families per run.** A new family occupies one slot on its first rank. Later ranks use picks from the 20-pick budget.
- **2 fusions per run.** Each requires rank 2 in both parent families and has a single rank.
- **Up to 3 cards per draft.** The opening draft always contains Bigger Shots, Rapid Fire, and Spread Shot. Subsequent drafts reserve a slot for an eligible fusion and one for an eligible family card when available. Remaining slots are drawn from the eligible pool. Cards are unique within a draft. A capped card, a family without an open slot, or a fusion with unmet requirements stays out of the pool.
- **One choice at a time.** The draft freezes waves, actors, projectiles, companions, and status timers. Use a click, tap, or keyboard or controller focus to select a card.

The HUD lists acquired abilities with their current levels under the soul counter. Open **Abilities** with a click or tap, **B** on keyboard, or **Y / Triangle** on a controller. The fight pauses while you read the current effects and ranks.

## Core cards

Core cards use the pick budget and have no family requirement. Values below are the totals at each rank unless a description says otherwise.

| Card | Ranks | Effect |
| --- | ---: | --- |
| Bigger Shots | 4 | Projectile width increases by 35%, 70%, 105%, or 140% relative to the stock blaster. The wider shot also has a swept collision radius of 0.221, 0.312, 0.403, or 0.494 m. |
| Rapid Fire | 4 | Raises the firing rate to 6.5, 8, 9.5, or 11 volleys per second. |
| Spread Shot | 2 | Fires 2 or 3 shots in a fan with 12° between the nominal directions. Every pellet carries the blaster's current upgrades. |
| Heavy Ink | 3 | Raises direct damage per pellet to 15, 18, or 21. Arc Ink uses the damage of the pellet that triggers it. |
| Piercing Ink | 2 | Each pellet can pass through 1 or 2 additional enemies. Damage retains 72% per pass. A pellet hits a given enemy once and stops on world geometry. |
| Second Wind | 2 | Raises max health by 20 or 40 and immediately heals 20 each time you take the card. |
| Quick Step | 2 | Reduces dash cooldown from 1.10 seconds to 0.92 or 0.74 seconds. |
| Soul Reach | 2 | Raises soul pickup range from 1.3 m to 2.1 or 2.9 m. Health pickups keep the 1.3 m range. |
| Light Foot | 2 | Raises movement speed from 7.5 m/s to 8.1 or 8.7 m/s. Dash speed stays at 22 m/s. |

## Families

Each family has three ranks. Families work alongside the blaster and each other.

| Family | Card | Ranks and behavior |
| --- | --- | --- |
| Fire | Ember Ink | Blaster hits apply a 3-second burn for 6, 8, or 10 damage per second, dealt in half-second ticks. A new hit refreshes the duration while the tick cadence continues. Burns on one target share a timer and do not stack. |
| Ice | Frost Ink | Blaster hits slow enemy movement for 2 seconds by 15%, 30%, or 45%. Bosses receive half the slow. Repeated hits refresh the duration. Firing cadence and attack timers are independent of movement speed. |
| Lightning | Arc Ink | Every fourth volley primes one arc. The first enemy hit by any pellet from that volley launches it. It jumps to up to 1, 2, or 3 distinct nearby enemies within 5, 6, or 7 m per jump. Each jump deals 40% of the triggering hit's blaster damage and needs a clear path. |
| Familiar | Inkwing | A bird selects a visible enemy within 14 m, flies toward it, and deals 20, 26, or 32 damage on contact. Its recharge after a hit is 2.4, 1.9, or 1.4 seconds. It returns to the player when idle. |
| Blades | Orbiting Kunai | Adds 1, 2, or 3 blades that orbit at 2.6 m. A blade deals 10, 12, or 14 damage on contact and needs a clear path from the player. All blades share a 0.65-second cooldown per enemy. |

## Fusions

| Fusion | Requires rank 2 in | Interaction |
| --- | --- | --- |
| Thermal Shock | Ember Ink + Frost Ink | A blaster hit on an already-chilled enemy triggers an 18-damage burst within 2.8 m of that enemy. World geometry shields targets from the burst. Each triggering enemy has its own 1.5-second cooldown. Frost Ink then refreshes the chill as usual. |
| Wildfire | Ember Ink + Arc Ink | Each arc bounce applies the current Ember Ink burn at full strength. It refreshes the shared burn timer on a target already burning. |
| Ice Blades | Frost Ink + Orbiting Kunai | Blade hits apply the current Frost Ink slow. They deal 30% extra blade damage if the target was chilled before the hit. |
| Stormwing | Arc Ink + Inkwing | Every landed swoop launches an arc using the current Arc Ink rank and 40% of the swoop's damage per jump. This arc is independent of the blaster's fourth-volley counter. |
| Feather Guard | Inkwing + Orbiting Kunai | A lethal swoop sends a pulse around the player. Enemies within 4.5 m and clear of obstructions take 5 damage per current blade. |

A secondary hit applies a status only when its fusion explicitly says so. Arc jumps, burns, and bursts skip the blaster hit path. A kill caused by Stormwing's arc does not count as an Inkwing swoop kill.

## Example builds

| Build | Families | Fusions | Complementary core cards |
| --- | --- | --- | --- |
| Crowd control | Fire, Ice, Lightning | Thermal Shock, Wildfire | Spread Shot applies burn and slow to more enemies. Rapid Fire produces more fourth volleys, while Piercing Ink carries statuses down a line. |
| Close-range escort | Ice, Familiar, Blades | Ice Blades, Feather Guard | Vigor from Second Wind helps in close range. Quick Step lets you reposition the orbit and bring the pulse near clustered enemies. |
| Mobile search party | Lightning, Familiar, Blades | Stormwing, Feather Guard | Light Foot and Soul Reach make it easier to collect from distant kills. Heavy Ink improves the blaster and its own arc. |

## Implementation and verification

- [RunBuild](../game/core/run_build.gd) owns card names, ranks, draft rules, and prerequisites.
- [Arsenal](../game/core/arsenal.gd) owns the familiar, blades, arc targeting, and fusion effects.
- [Enemy](../game/core/enemy.gd) owns burn, chill, and per-enemy cooldowns. [Projectiles](../game/core/projectiles.gd) resolves piercing and blaster impacts.
- [HUD](../game/ui/hud.gd) shows the three cards, current rank opportunities, family and fusion capacities, and the two parents of each offered fusion.
- Run `make check` for the headless gameplay checks. Run `make capture CAPTURE_NAME=arsenal-cards CAPTURE_ARGS=--capture-upgrades=arsenal` to capture a draft with eligible companion fusions.
