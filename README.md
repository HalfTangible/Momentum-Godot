# Momentum (Godot port)

This repository is a Godot adaptation of the Unity project at
[HalfTangible/Momentum](https://github.com/HalfTangible/Momentum). The Unity
repository was inspected read-only and has not been changed.

## Running

Open `project.godot` with Redot 26.2 or Godot 4.5 or later, or run the project
with the engine executable. The project starts on the Winlu exterior overworld. New maps can be painted in
the editor from `scenes/maps/map_template.tscn`; see `docs/map-painting.md`.

- Move with **WASD** or the **arrow keys**.
- Walk into a marked forest encounter to start a battle.
- Choose an ability category and then an ability. The enemy takes turns
  according to the current Momentum totals.
- Use **Return to forest** after a battle.
- Open `scenes/debug/combat_test_room.tscn` and run it with **F6** to start a
  Quick Test 1v1. Pick a sheet for each side, override starting values, then
  press **Start Fight**.

## Ported gameplay

- A traversable overworld using Winlu Fantasy Exterior 48-pixel RPG tiles,
  expanded A1/A2 autotiles, and the existing top-down character sprites.
- Three one-time encounters, each selecting a Goblin, Wolf, or Slime.
- The source test combatants' baseline stats: 100 Health, 10 Momentum,
  10 Motive, and 3 Skill.
- Motive is at least 1, so every fighter recovers Momentum on a round refresh.
- Momentum-based turn order and round refreshes. An attack overwhelms when
  `user Momentum + user Skill >= target Momentum + 2 * target Skill`;
  overwhelming damage is doubled.
- Multi-hit attacks check Overwhelm for each hit and spend their configured
  Momentum cost per hit. A Ward cancels just one hit and is consumed even when
  that hit belongs to a multi-hit attack.
- Delayed spells pay their cost when cast, then resolve at the caster's next
  turn using the Momentum value recorded at casting. Resolving a spell uses up
  that turn.
- A small menu-driven ability set based on the source test assets: Basic Attack,
  Combo, Firebolt, Heavy Attack, Shield, Grit, and Ward.
- Reusable Godot `CharacterSheet` and `AbilityDefinition` resources in `data/`
  drive the Hero and the Goblin, Wolf, Slime, Assassin, and Bruiser profiles.
- Combat cards show Skill, Motive, and the Momentum needed to Overwhelm. Hover
  an ability to preview expected damage, Overwhelm, remaining Momentum, and
  whether you act again, the enemy acts, or a new round begins.
- Hits flash the struck combatant and spawn floating damage numbers. Overwhelm
  hits use larger red numbers, a heavier flash, and a short jolt. Combo hits
  stagger so each number stays readable. Wards pop a **WARD** label.
- `scenes/debug/combat_test_room.tscn` launches the real battle scene with
  custom 1v1 starting values for tuning.

The port preserves the prototype's game intent, not the Unity implementation's
full feature set. Ability effects have been adapted to a compact playable
subset; the source's in-progress Counter behavior and its editor-authored
ability framework are not reproduced.

## Migration gaps

- The Unity dialogue graph/editor and its dialogue assets are not wired into the
  playable scene; the checked-in dialogue assets do not provide a finished
  story flow.
- Unity-only inspectors, custom ability/dialogue editors, ScriptableObject
  authoring tools, and editor tests have no direct Godot counterpart here.
- The source has a single forest map and a test battle scene, not a finished
  campaign, party system, progression loop, save system, or complete enemy
  roster. The Godot project does not claim those features.
- The original test combat has behaviors and turn details that are unfinished
  or inconsistent. The port implements the central Momentum/Overwhelm loop and
  representative test abilities, not bit-for-bit Unity combat parity.
- Starter monster values and loadouts are Godot-side prototype data, not
  migrated, balanced Unity character sheets; the source's Assassin sheet is
  empty and its Goblin data is only partially configured.

## Art credits

The overworld uses the Winlu Fantasy Exterior remaster tileset supplied with
this project. Sheet layout notes are in `assets/tiles/winlu/README.md`.
The earlier commissioned `assets/tiles/summer_forest_atlas.png` is kept unused
for later placement. The character sprite sheets are from the source
repository's ZeggyGames top-down character pack (itch.io). Verify each pack's
license terms before redistributing the art outside this project.

## Quick Test room

Open `scenes/debug/combat_test_room.tscn` in Redot or Godot and run the current
scene with **F6**. Choose a character sheet or archetype for the player and
enemy, including Assassin (high starting Momentum, low Motive) and Bruiser
(lower starting Momentum, higher Motive). Override Health, Momentum, Skill,
Motive, Shield, and Wards, then press **Start Fight**. The room launches
`scenes/battle.tscn`, so the fight uses the live combat rules. After a test
fight, **Rematch (Same Values)** repeats the same starting numbers and
**Edit Values** returns to the setup screen.

## Validation


With Redot or Godot installed, import/parse the project headlessly with:

```text
godot --headless --editor --path . --quit
```

Then smoke-test the main scene with:

```text
godot --headless --path . --quit-after 3
```

Run the focused combat checks with:

```text
godot --headless --path . --script res://tests/gameplay_checks.gd
```

Verify battle controls fit the 480×270 logical viewport with:

```text
godot --headless --path . --script res://tests/ui_layout_checks.gd
```

Verify the Quick Test room, rematch overrides, and Overwhelm previews with:

```text
godot --headless --path . --script res://tests/combat_test_room_checks.gd
```

Verify the shared Winlu TileSet terrains, peering bits, and map scenes with:

```text
godot --headless --path . --script res://tests/tileset_terrain_checks.gd
```
