# Creating and playing dialogue

Dialogue is authored as Resources and edited in Godot's Inspector. A
`DialogueTree` contains `DialogueBranch` resources. Each branch has a sequence
of portrait-and-text `DialogueBox` resources, then either choices or an
automatic link to another branch. `DialogueManager` is an autoload that
displays the dialogue panel and routes the player through the tree.

## Create a tree

1. Create a `DialogueTree` resource under `data/dialogue/`.
2. Give it a unique, stable `tree_id` and set `starting_branch_id`.
3. Add `DialogueBranch` resources to **Branches**. Each needs a unique
   `branch_id`.
4. Add `DialogueBox` resources to a branch's **Boxes** array. Set the speaker,
   dialogue text, and optional portrait texture. Boxes display in array order.
5. Add choices to a branch's **Choices** array to show options after its last
   box. Give each `DialogueChoice` a unique-in-that-branch `choice_id`, option
   text, and an existing `target_branch_id`. Leave the target empty to end the
   conversation.
6. For a branch with no choices, set `next_branch_id` to automatically continue
   to another branch. Leave it empty to end the tree.
7. Add the tree to `data/dialogue/dialogue_catalog.tres` in **Trees**.

Branches may be linked or reused; choice conditions and effects let one tree
react to the player's earlier decisions. A branch's choices are filtered by
their **Required Flags** dictionary (`flag_id: bool`). Selecting an option
applies its **Set Flags** dictionary (`flag_id: bool`) through
`QuestManager.set_flags`, so choice effects are saved alongside quest progress.
If every choice is hidden, the branch follows its automatic next branch or ends.

## Start a conversation

Call the manager from an NPC interaction or other game event:

```gdscript
DialogueManager.start_dialogue(&"village_intro")
```

The panel advances with **Enter/Space** or its **Continue** button. At a choice,
click an option, move with **Up/Down** or **Tab**, confirm with **Enter/Space**,
or press **1** / **2** for the first options. The manager emits `dialogue_started`,
`choice_selected`, and `dialogue_finished` signals so game code can react to
the conversation lifecycle. Overworld movement pauses while a conversation is
open and resumes when it ends.

Portraits are optional `Texture2D` resources; if one is omitted, the dialogue
text expands into the unused space. The forest example uses the existing Hero
idle sprite as a portrait.

## Example: forest quest dialogue

`data/dialogue/forest_quest_start.tres` plays once when `scenes/world.tscn`
loads, as named by `data/maps/forest.tres`. It keeps the original first line, then asks **Are you ready to go?**
with **Yes** and **No**. **Yes** continues to **Good! Time to kick some hide.**
**No** continues to **Well, okay, have fun dying**. Both branches then show
**Fight three battles to prove yourself.** `data/dialogue/forest_quest_end.tres`
plays once after the last forest encounter is won. Returning from battle does
not replay either conversation. The flags `dialogue.forest_quest.start_seen`
and `dialogue.forest_quest.end_seen` record that each tree has finished for the
current session. Those flags are written to disk only when the player clicks
**Save**. If the game is closed without saving, the next launch starts fresh.

Quick Test skips both trees so combat setup stays uninterrupted.

Run the focused branch-routing check with:

```text
godot --headless --path . --script res://tests/dialogue_system_checks.gd
godot --headless --path . --script res://tests/quest_flow_checks.gd
```
