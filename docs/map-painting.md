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
   - **Grass**, **Dirt Path**, **Stone**, **Cobble**, **Water**, **Deep Water**, **Shallow Water**, **Ice**, **Dark Water**, **Dirt Water**, **Swamp**, **Lava**, and **Wall Top** use corner-and-side matching.
   - **Wall Face** uses side matching and belongs on **Cliffs**.
4. Paint with the Terrain brush. Godot/Redot chooses the matching 48×48 tile from the expanded Winlu autotile atlas.
5. Erase with the eraser or by painting a different terrain on the same layer.

Water and the other liquids animate at 2 FPS. The creek already painted on `scenes/world.tscn` uses the same water tiles, so it animates without being repainted. Water, lava, the other liquids, wall tops, wall faces, and solid props already have collision polygons, so painted blocking tiles stop the player in-game.

Waterfall stamps are in the TileSet as `waterfall_water`, `waterfall_ice`, `waterfall_dark`, `waterfall_swamp`, and `waterfall_dirt`. Select the **Tiles** tab, pick one stamp, and click once on **Water** or **Props**. Each stamp is 2 tiles wide and animates.

## Stamp props

Maps do not place trees or other props automatically. Paint them yourself.

1. Select **Props**. Trees belong on **Props**, not **Overhead**.
2. Open the **Tiles** tab.
3. For whole trees, choose one of the stamp sources:
   - `stamp_tree_oak.png`
   - `stamp_tree_pine.png`
   - `stamp_tree_round.png`
   - `stamp_tree_small.png`
   Each stamp is one complete tree. Click once on **Props** to place it. Collision sits on the drawn trunk and roots, and the canopy y-sorts over the player when you walk behind it.
4. D-sheet trees and dead trees can also be painted one 48×48 tile at a time on **Props**. Keep the sheet layout: canopy tiles above, trunk or stump tiles on the bottom row of that tree. Canopy tiles have no collision. Only the bottom row blocks, and the polygon sits on the drawn trunk and roots rather than the empty bottom of the tile. Those tiles y-sort from the trunk baseline, so the canopy covers the player from behind.
5. C-sheet potted trees use the same rule. Paint the canopy and pot together on **Props**.
6. For other objects, choose an atlas source:
   - **A5** for extra floors, stairs, and cliff pieces
   - **B / C / D** for buildings, furniture, fences, signs, rocks, and bushes
   - **Roofs / Roofs 2** for overhead roof pieces
7. Multi-tile buildings can still be painted one 48×48 tile at a time.

Use **Overhead** for roofs so they draw above the player. Roof tiles do not add collision. Do not put trees on **Overhead**; that layer always covers the player, even when you stand in front of the trunk.

`scenes/world.tscn` already has hand-painted props on **Props**, including a pine stamp and three D-sheet dead trees. Leave those placements as they are.

## Place animated props

Winlu's animated character sheets live in `assets/tiles/winlu/characters/`. Ready-to-place scenes are in `scenes/props/winlu/`.

1. Open the map scene.
2. Drag a prop scene from the FileSystem dock into the scene tree, or instance it under the map root.
3. Move it into place. The node origin is the bottom center of the sprite.

Place tall animated props such as `glowing_tree_*` under the map root. Their origin is the bottom center, they share the Props z-index, and glowing trees collide only at the trunk so the canopy can cover the player.

These scenes loop on their own:

- `waterwheel_*` and `waterwheel_vertical_*`
- `glowing_tree_*`
- `smith_*`
- `lamp_*`, `banner_*`, `sign_*`, `chimney_*`, `statue_*`, `roof_window_*`, `decoration_*`
- `diagonal_water_*` and `waterfall_foam_*`

Drawbridges use the sheet columns as lowered, moving, and raised poses. The rows are the raise/lower sequence:

- `big_drawbridge_lowered` / `bigger_drawbridge_lowered`
- `big_drawbridge_raised` / `bigger_drawbridge_raised`
- `big_drawbridge_lowering` / `bigger_drawbridge_lowering` play the sequence once

Maps do not instance these props automatically.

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
godot --headless --path . --script res://tools/build_winlu_props.gd
```

The TileSet rebuild does not rewrite `scenes/world.tscn`.

Leave `assets/tiles/summer_forest_atlas.png` unchanged.
