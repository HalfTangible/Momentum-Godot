# Momentum (Godot port)

This repository is a Godot adaptation of the Unity project at
[HalfTangible/Momentum](https://github.com/HalfTangible/Momentum). The Unity
repository was inspected read-only and has not been changed.

## Running

Open `project.godot` with Redot 26.2 or Godot 4.5 or later, or run the project
with the engine executable. The project starts on the Winlu exterior overworld. New maps can be painted in
the editor from `scenes/maps/map_template.tscn`; see `docs/map-painting.md`.
Every playable map uses `scripts/overworld.gd` so encounters and battles stay on
that map. The player scene is `scenes/characters/player.tscn`; see
`docs/characters.md` to edit collision or make another character. `GameState` talks to the registered overworld host instead of probing
the current scene. Forest story, quest, and encounter IDs live on
`data/maps/forest.tres`. Overworld, battle, and dialogue chrome live in
`scenes/ui/` so a later restyle can edit those scenes. Dialogue input is handled
only by the dialogue panel.

- Move with **WASD** or the **arrow keys**. These are InputMap actions
  `move_left`, `move_right`, `move_up`, and `move_down`.
- Walk into a marked forest encounter to start a battle on the same map.
- Choose **Attack**, **Skills**, **Defend**, or **Pass**. Click a battler, or
  use **Tab / Q / E**, to pick a target. The highest current Momentum among
  living fighters acts next. Passing sets Momentum to one below the highest
  other living fighter, without raising it.
- Press **L** to toggle the battle log, and **F3** to toggle debug stat lines.
- Use **Continue** after a battle to resume exploring from the same spot.
- Open `scenes/debug/combat_test_room.tscn` and run it with **F6** to start a
  Quick Test. Configure 1 to 4 slots per side, pick a sheet, override starting
  values, then press **Start Fight**.
- Create quest definitions and objectives in the Inspector; see
  `docs/quest-authoring.md` for the event/flag API and turn-in flow.
- Author portrait-and-choice dialogue trees in the Inspector; see
  `docs/dialogue-authoring.md` for branches, choices, and flag conditions.
- Play the forest example: starting dialogue appears when the map loads, then
  win all three marked encounters. A lost fight leaves that encounter in place.
  Ending dialogue plays once after the last victory. **Continue**, **Enter**,
  or **Space** advances dialogue. At **Are you ready to go?**, choose **Yes**
  or **No** with the mouse, arrow keys, or **1** / **2**. Click **Save** in the
  top-right to write the game. Editor and debug runs save to
  `res://saves/game.json`; release exports use `user://game.json`. The save
  keeps the map, player position, party, quests, and cleared encounters.
  Without a save, the next launch starts fresh and plays the opening dialogue
  again. A bad save shows an error on the overworld instead of failing silently.

## Ported gameplay

- A traversable overworld using Winlu Fantasy Exterior 48-pixel RPG tiles,
  expanded A1/A2 autotiles, and the existing top-down character sprites.
- Three one-time encounters, each selecting a Goblin, Wolf, or Slime.
- The source test combatants' baseline stats: 100 Health, 10 Momentum,
  10 Motive, and 3 Skill.
- Motive is at least 1, so every fighter recovers Momentum on a round refresh.
- A party roster of 1 to 4 members, defaulting to Hero for overworld travel.
  Companion sheets for Vanguard, Mage, and Scout sit alongside Hero.
- Momentum-based turn order across up to 4v4 living fighters. The player side
  wins Momentum ties, then the lowest slot on that side acts. An attack
  overwhelms when
  `attacker Momentum + attacker Skill >= target Momentum + target Skill + target effective Grit`;
  overwhelming damage is doubled. Effective Grit is the fighter's base Grit
  plus a round bonus. Sheets currently set base Grit equal to Skill.
- A New Round refresh triggers whenever any single living fighter's Momentum is
  `<= 0`. Every living fighter gains `+Motive` (still at least 1) and the round
  Grit bonus resets to 0. Base Grit does not reset. KO'd fighters are excluded
  from turns, targeting, and refreshes.
- Multi-hit attacks check Overwhelm for each hit and spend their configured
  Momentum cost per hit. A Ward is on or off: it cancels the next hit, drains
  2 Momentum from the attacker, then turns off. A fighter who is already warded
  cannot gain a second Ward.
- Shield absorbs damage before Health. If a damaging hit leaves any Shield
  standing, that Shield recovers 1 afterward, never above its value before the
  hit. Multi-hit moves apply this recovery after each hit that left the Shield
  standing.
- Cover redirects the next single-target attack aimed at a chosen ally onto the
  covering fighter. Cover lasts until it triggers or until the coverer's next
  turn, whichever comes first.
- Delayed spells pay their cost when cast, then resolve at the caster's next
  turn using the Momentum value recorded at casting. Resolving a spell uses up
  that turn. Battlers mark the caster (`Casting Firebolt -> Mage`) and the target
  (`Targeted by Firebolt`) so a Ward can be raised before the spell lands.
- Encounters pause overworld movement, center the camera on the encounter, and
  place the party and enemies on nearby walkable tiles in a staggered formation.
  Positions are visual only. Allies and enemies currently share the same
  character sprite; enemies face the party and use a red ground marker.
- A small menu-driven ability set based on the source test assets: Basic Attack,
  Combo, Firebolt, Heavy Attack, Shield, Grit, Ward, Cover, and Arcane Shield.
- Reusable Godot `CharacterSheet` and `AbilityDefinition` resources in `data/`
  drive the Hero and the Goblin, Wolf, Slime, Assassin, and Bruiser profiles.
  Each sheet has a stable `character_id`. Runtime fighters are `Combatant`
  objects, and unknown enemy IDs no longer fall back to Goblin.
- Each battler has an HP bar, name, and status icons above their head. Debug
  stat lines show Momentum, Skill, Grit, and Motive, with Grit reading `Gr3` or
  `Gr3+2` while a round bonus is active. Those debug lines sit behind
  `show_debug_stats` (default on). Shield, Grit, Ward, Cover, and casting
  markers appear as compact icons. Hover an icon for a short explanation.
- Hover an ability to preview expected damage, Overwhelm, remaining Momentum,
  and whether you act again, the enemy acts, or a new round begins. Attack
  previews use the same Shield, Ward, and Grit math as live hits, for example
  `34 dmg -> 12 after Shield` or `Blocked by WARD · attacker -2 Mom`. Hover Pass
  to preview the Momentum drop and who acts next.
- Hits flash the struck combatant and spawn floating damage numbers. Overwhelm
  hits use larger red numbers, a heavier flash, and a short jolt. Combo hits
  stagger so each number stays readable. Wards pop a **WARD** label.
- `scenes/debug/combat_test_room.tscn` launches the overworld battlefield with
  custom 1v1 to 4v4 starting values for tuning.

The port preserves the prototype's game intent, not the Unity implementation's
full feature set. Ability effects have been adapted to a compact playable
subset; the source's in-progress Counter behavior and its editor-authored
ability framework are not reproduced.

## Migration gaps

- The Unity dialogue graph/editor is not ported. Godot uses Inspector-authored
  quest and dialogue Resources, with a forest clear example on the test map.
- Unity-only inspectors, custom ability/dialogue editors, ScriptableObject
  authoring tools, and editor tests have no direct Godot counterpart here.
- The source has a single forest map and a test battle scene, not a finished
  campaign, progression loop, save system, or complete enemy roster. The Godot
  project adds a compact 1-4 party roster and 4v4 combat on top of that port.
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
scene with **F6**. Use **1v1 Classic**, **2v2 Frontline + Assassin**, or
**4v4 Full Party**, or add/remove slots yourself. Choose a character sheet for
each slot, including Hero, Vanguard, Mage, Scout, Assassin, and Bruiser.
Override Health, Momentum, Skill, Grit, Motive, Shield, and the Ward toggle, then press
**Start Fight**. The room launches the overworld battlefield, so the fight uses
the live combat rules. After a test fight, **Rematch (Same Values)** repeats the
same starting numbers and **Edit Values** returns to the setup screen.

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

Verify quest progress, persistence, dialogue branching, and the forest example
flow with:

```text
godot --headless --path . --script res://tests/quest_system_checks.gd
godot --headless --path . --script res://tests/dialogue_system_checks.gd
godot --headless --path . --script res://tests/quest_flow_checks.gd
```

Verify the Quick Test room, 4v4 rematch overrides, Overwhelm previews, and
defense-aware damage previews with:

```text
godot --headless --path . --script res://tests/combat_test_room_checks.gd
```

Verify the shared Winlu TileSet terrains, peering bits, and map scenes with:

```text
godot --headless --path . --script res://tests/tileset_terrain_checks.gd
```

Verify that walking into a marked encounter starts a battle with:

```text
godot --headless --path . --script res://tests/encounter_walk_checks.gd
```

Verify trunk-only tree collision and canopy draw order with:

```text
godot --headless --path . --script res://tests/tree_layering_checks.gd
```

GitHub Actions runs the same suites on push and pull request.
