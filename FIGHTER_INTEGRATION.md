# Full-color fighter integration

Choose **Kratos** for either side in Character Selection. Fresh profiles select him
on both sides. Existing saved roster choices continue to load. Arcade, Survival,
and Tournament rotate the opponent after the opening match. Boss Rush keeps its
named CPU roster.

## Scale and origin

The supplied PNG files are unchanged. All 17 are horizontal strips with
640 × 448 RGBA cells. The stand silhouette is 168 source pixels tall, with
a measured alpha rectangle at (158, 208, 159, 168). The asset uses a uniform
1.04 visual scale and a ground pivot at (214, 376), in source pixels. Normal
play renders the body about 168–182 screen pixels tall as the camera moves.
The CharacterBody2D retains unit scale and its origin is at the feet.

Animation offsets use the same horizontal body anchor. Walk and spear clips
have small authored vertical corrections. The jump clips compensate for the
upward movement baked into the frames so the physics jump sets the actual
height. The physical capsule is 61 × 156 game units, with a separate 63 × 151
standing hurtbox. Weapons do not resize either shape. The full-color sprite
uses white modulation in its normal state. Player colors appear on the HUD,
ground markers, and combat effects.

Press **F3** in a match to toggle the origin markers, physical bounds, current
hurtbox, active attack box, animation and frame, scale, and facing direction.

## Weapon controls

| Move | Player 1 | Player 2 |
|---|---|---|
| Chained blades / purple blade follow-up | F or Shift | Comma or left mouse |
| Heavy gauntlet | G | Period |
| Gauntlet uppercut | S + G | Down + Period |
| Spear / extended chain on combo | H | Slash |
| Sword slam | G in the air | Period in the air |
| Shield Pulse | E | K |
| Wrath Unleashed | Q | L |
| Weapon transition | Z | Semicolon |

Existing movement, guard, throw, and dash bindings are in README.md. Startup,
active frames, recovery, and energy still use the shared combat controller.
Active weapon cels now define capsule endpoints and tolerance in 640 × 448
source-cell coordinates. The controller applies the cel's pivot, visual scale,
and facing sign to the capsule, then tests it against the defender's hurtbox.
During an active window it also tests the sweep between successive capsule
positions. Normal and purple blade releases start at the visible curled blade
and sweep out to the tip. The chain itself does not deal persistent damage.

| Weapon clip | Active cels (zero-based) |
|---|---|
| Normal and purple blades | 2–3 |
| Extended normal and purple chains | 2–4 |
| Heavy gauntlet | 2 |
| Gauntlet uppercut | 1–2 |
| Spear | 2–7 |
| Shield energy beam | 2–6 |
| Sword | 2–4 |
| Ultimate burst | 2 |

Unlisted cels do not deal damage. The shared move data specifies startup,
active, and recovery time in 60 Hz ticks. Alternate versions of a weapon share
cel geometry and can have different frame timing and damage. For example, the
normal chain uses 8 startup, 5 active, and 15 recovery ticks. Each target can
resolve one contact per attack, including guards and parries. F3 draws grey
previews during inactive time, red active capsules, and amber sweeps.

## Add a fighter

1. Keep the PNGs in a dedicated fighter asset directory. Measure the standing
   figure with its alpha bounds, and pick a fixed body and ground anchor.
2. Create a resource with the script fighter_data.gd. Fill its textures, cell
   dimensions, animation slices, portrait, scale, pivots, movement and resource
   limits, physical and hurtbox dimensions, attack overrides, and cue mappings.
   A prebuilt SpriteFrames resource can be assigned in place of strip definitions.
3. Register that resource in COSTUMES in fight_data.gd. Keep roster entries in
   the same order to preserve saved selections. The shared combat controller
   and scenes need no fighter-specific code changes.
4. Verify both facings and the attack contact frames with F3.

The supplied stand and guard have one cel each. Running uses the walk strip
at a speed appropriate to velocity, crouch uses the guard pose, and victory
uses stand. The standalone sword effect remains available as a separate clip;
the sword attack displays its own effect frames. Long-session match balance
and every attack against both arena edges still need manual playtesting.
