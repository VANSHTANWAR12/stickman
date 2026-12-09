# Stickman: Ascension

Open `project.godot` in **Godot 4.7.2** and press **F5**. Allow the editor to import the source art on the first launch. The game uses the Compatibility renderer.

## Play

| Action | Player 1 | Player 2 |
|---|---|---|
| Move | A / D | Left / Right |
| Jump | W | Up |
| Crouch / low modifier | S | Down |
| Light attack | F or legacy Shift | Comma or left mouse |
| Heavy attack | G | Period |
| Kick | H | Slash |
| Block and timed parry | R | I or right mouse |
| Dash and dodge | T | N |
| Throw | J | M |
| Class special | E | K |
| Ultimate | Q | L |
| Taunt | Z | Semicolon |

Escape pauses. A controller can use its left stick to move, A to jump, X/Y/B for light/heavy/kick, left shoulder to block, right shoulder to dash, stick clicks for special/throw, and Back to use the ultimate. Start pauses. Use Settings to remap keyboard controls. The game has bindings for two controllers.

Hold crouch while using heavy or kick for an uppercut or sweep. In the air, those buttons can trigger a slam or flying kick. A confirmed light hit can chain into a follow-up after its active frames. Consecutive hits scale down in damage, and aerial launches have a juggle cap. Blocking consumes stamina, while starting a guard just before contact can parry. Throws bypass guard. Successful attacks and defense build energy for the fighter's special and ultimate.

## Modes

- **Local Multiplayer** and **VS CPU** play a configurable first-to-rounds match. VS CPU has six difficulty levels.
- **Arcade** has six progressively harder opponents. **Survival** has eight opponents and carries health forward with a small heal.
- **Boss Rush** has six bosses with class-specific specials, heavier health pools, and phase changes.
- **Tournament** plays a quarterfinal, semifinal, and final.
- **Training** has an unlimited timer and a configurable standing, guarding, or CPU dummy.
- **Chaos** randomizes classes. Optional hazards are available in Chaos and Sandbox.
- **Sudden Death** is a single round with 12 HP per fighter.
- **Sandbox** supports configurable damage, full starting energy, and an invulnerability option.

## Presentation and settings

The seven classes use distinct ratings, colors, special attacks, and ultimates. The twelve arena presets use the original pixel-art stage with different lighting, ambient sound, and weather. Casual modes can show breakable props. Match UI, statistics, keyboard bindings, settings, and cosmetic progression are saved locally in `user://ascension.cfg`.

Music, effects, and ambience have separate mixer controls. Reduced motion and flashing, shake, hit-stop, particle density, and knockout slow motion are adjustable.

## Validation and limits

Godot 4.7.2 Windows runtime checks covered all ten mode entry points, local input, CPU movement, frame-timed hit detection, single-hit gating, parry, dodge, specials, pause, knockout results, persistence, and the Windows audio mix. Graphical checks covered the menu, match, and an impact sequence.

Arenas share the original collision layout and pixel-art layers. Several moves reuse existing sprite clips with frame timing, rotation, and procedural effects. Environmental interaction is limited to props and an optional telegraphed strike. The game remains offline. Controller bindings are implemented, with physical controllers and long-session balance still to be tested. Existing desktop and Web exports need to be rebuilt from the upgraded source.

The existing `readme.txt` retains the supplied asset credit.
