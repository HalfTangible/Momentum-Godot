# Painting Winlu maps in Godot/Redot

The overworld tiles live in a shared TileSet at
`assets/tiles/winlu/winlu_exterior.tres`. New maps start from
`scenes/maps/map_template.tscn`.

## Create a map

1. In the FileSystem dock, duplicate `scenes/maps/map_template.tscn`.
2. Rename the copy, for example `scenes/maps/village.tscn`.
3. Open the new scene. Select a `TileMapLayer` such as **Ground** or **Paths**.
4. Open the **TileMap** bottom panel.

The template already fills **Ground** with grass and includes these layers:

| Layer | Use |
| --- | --- |
| Ground | Base grass and large ground fills |
| Paths | Dirt, stone, and cobble paths |
| Water | Creek and pond water |
| Cliffs | Wall tops and wall faces |
| Detail | Small ground accents |
| Props | Trees, rocks, fences, signs, buildings |
| Overhead | Roofs and other tiles drawn above the player |

## Paint terrains

1. Select the layer you want to edit.
2. In the TileMap panel, open the **Terrains** tab.
3. Pick a terrain:
   - **Grass**, **Dirt Path**, **Stone**, **Cobble**, **Water**, **Wall Top** use corner-and-side matching.
   - **Wall Face** uses side matching and belongs on **Cliffs**.
4. Paint with the Terrain brush. Godot/Redot chooses the matching 48×48 tile from the expanded Winlu autotile atlas.
5. Erase with the eraser or by painting a different terrain on the same layer.

Water, wall tops, wall faces, and solid props already have collision polygons, so painted blocking tiles stop the player in-game.

## Stamp props

Maps do not place trees or other props automatically. Paint them yourself.

1. Select **Props** or **Overhead**.
2. Open the **Tiles** tab.
3. For whole trees, choose one of the stamp sources:
   - `stamp_tree_oak.png`
   - `stamp_tree_pine.png`
   - `stamp_tree_round.png`
   - `stamp_tree_small.png`
   Each stamp is one complete tree. Click once on **Props** to place it. The trunk already has collision.
4. For other objects, choose an atlas source:
   - **A5** for extra floors, stairs, and cliff pieces
   - **B / C / D** for buildings, furniture, fences, signs, rocks, and bushes
   - **Roofs / Roofs 2** for overhead roof pieces
5. Multi-tile buildings and D-sheet trees can still be painted one 48×48 tile at a time.

Use **Overhead** for roofs so they draw above the player. Roof tiles do not add collision.

## Run the map

- Press **F6** with the map scene open, or set it as the main scene in Project Settings.
- `scripts/map_runtime.gd` uses the shared overworld host: player, camera, bounds, HUD, Save, and on-map battles.
- Assign a `MapDefinition` resource for spawn, quests, dialogue, and encounters. You can also add an `EncounterMarker` child. Set `encounter_id`, optional `enemy_names`, and `marker_tint`.
- Move with **WASD** or the arrow keys.

`scenes/world.tscn` is the existing playable overworld. It uses the same TileSet and the same host. Hand-painted tiles in that scene are left alone at runtime.

## Rebuild tiles

If a Winlu source sheet changes, expand the autotiles and rebuild the TileSet:

```text
python3 tools/expand_winlu_autotiles.py
godot --headless --editor --path . --quit
godot --headless --path . --script res://tools/build_winlu_resources.gd
```

Leave `assets/tiles/summer_forest_atlas.png` unchanged.
