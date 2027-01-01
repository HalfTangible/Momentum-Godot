# Creating and completing quests

Godot supports object-oriented design. A quest is an editable `QuestDefinition`
Resource, and each objective is a `QuestObjective` Resource. These are data
objects, not scene nodes. `QuestManager` is an autoload that owns the player's
runtime progress in memory. The overworld **Save** button writes the versioned
game save through `SaveManager`. `SavePaths.default_save_path()` chooses the
file: editor and debug runs use `res://saves/game.json`, which can appear in
the FileSystem dock after a rescan. Exported release builds use
`user://game.json`. Startup still loads an existing save. If there is no save,
the game starts fresh. A corrupt save reports an error on the overworld.

## Create a quest

1. In the FileSystem dock, create a new `QuestDefinition` resource and save it
   under `data/quests/`, for example `forest_rescue.tres`.
2. Set a unique, stable `quest_id`, a title, and a description.
3. Add `QuestObjective` resources to **Objectives**. Give each objective a
   unique `objective_id` within that quest and a player-facing description.
4. For objectives counted by gameplay events, select **EVENT**, set an
   `event_id`, and set the required **Target Count**. For example, use
   `talk.village_elder` for an NPC interaction or `defeat.forest_goblin` for
   defeating a specific enemy.
5. For a yes/no story marker, select **FLAG**, provide a `flag_id`, and leave
   the target count at 1.
6. Add the quest resource to `data/quests/quest_catalog.tres` in its **Quests**
   array. Use unique IDs; changing an ID later starts a new quest state.
7. Fill in the quest's **Reward** dictionary. Rewards are configuration data
   and are not copied into the save file.

An objective is complete when its progress reaches its target. A quest is
complete when it has at least one objective and all objectives are complete.
Completion makes it eligible for turn-in; it does not turn itself in.

## Connect gameplay to objectives

Start a quest when the player accepts it:

```gdscript
QuestManager.start_quest(&"forest_rescue")
```

Report repeatable actions from the code that performs them. One call can
increment by more than one:

```gdscript
QuestManager.record_event(&"talk.village_elder")
QuestManager.record_event(&"defeat.forest_goblin")
QuestManager.record_event(&"collect.puppy", 1)
```

Set or clear story flags for one-time state changes, such as entering or leaving
a map:

```gdscript
QuestManager.set_flag(&"map.forest.exited")
QuestManager.set_flag(&"door.cellar.open", false)
```

For a choice that changes several flags at once, use `QuestManager.set_flags({...})`.

Event and flag names are chosen by the game code; matching quest objectives
advance whenever that event is reported or flag changes. `record_event` only
advances active quests. Flags are global and are saved even when no active quest
currently uses them.

An NPC can check whether it should offer a reward, then turn the quest in:

```gdscript
if QuestManager.can_turn_in(&"forest_rescue"):
    QuestManager.turn_in_quest(&"forest_rescue")
```

`turn_in_quest` emits `quest_turned_in(quest_id, reward)`. Connect a reward
handler to that signal to apply coins, items, or other effects; those systems
are not part of the current prototype. The manager records that the quest was
turned in, so it cannot be claimed twice. Read state using `is_quest_active`,
`is_quest_complete`, `is_quest_turned_in`, `is_objective_complete`,
`get_objective_progress`, and `get_flag`.

Quest and flag changes stay in memory until the player clicks **Save**.
The overworld **Save** button writes `SaveManager.save_game()` and shows
**Game saved**. The save contains version, map path, player position, party
and HP, cleared encounters, objective progress, active/turned-in status, and
global flags. It does not contain quest definitions or rewards; those remain
in the project's Resources. Cleared encounters are stored in
`GameState.cleared_encounters`, not as a second flag list.

Call `SaveManager.reset_save()` to clear runtime state and delete the current
save. Tests use that helper so leftover progress does not leak between runs.

## Example: Clear the Forest

`data/quests/clear_the_forest.tres` is the playable example on
`scenes/world.tscn`. `data/maps/forest.tres` starts that quest on load and
lists the three encounters. Each marked encounter records
`defeat.forest_encounter` only after a victory. A lost battle leaves that
encounter in place and does not advance the objective.

The three encounters are `forest_edge`, `creek_path`, and `old_grove`. Winning
one records that encounter in `GameState.cleared_encounters`, which keeps that
marker gone after a save and reload. After the third victory, ending dialogue
plays and the quest turns in.

Quick Test (`scenes/debug/combat_test_room.tscn`) uses the same map for
battlefield placement and skips this quest flow.

To play it:

1. Run the project. Starting dialogue appears on the forest map.
2. Press **Continue**, **Enter**, or **Space** through the opening lines.
   When asked **Are you ready to go?**, pick **Yes** or **No** with the mouse,
   arrow keys, or **1** / **2**.
3. Walk into a marked encounter and win the fight. A loss leaves the marker
   available.
4. Repeat until all three encounters are won. Ending dialogue plays once, then
   control returns.
5. Click **Save** in the top-right to keep map, position, party, quest
   progress, and dialogue flags. In the editor, that writes
   `res://saves/game.json`. Without a save, the next launch starts fresh and
   plays the opening again.

## Check the system

Run the focused persistence and objective checks with:

```text
godot --headless --path . --script res://tests/quest_system_checks.gd
godot --headless --path . --script res://tests/quest_flow_checks.gd
```
