# Winlu Fantasy Exterior

These files are the Winlu Fantasy Exterior remaster sheets used by the overworld.

## Sheet layout

All tilesets use a **48×48** RPG Maker MV/MZ grid.

| Sheet | Size | Grid | Layout |
| --- | --- | --- | --- |
| `Fantasy_Outside_A1.png` | 768×576 | 16×12 | Animated water / waterfall autotiles |
| `Fantasy_Outside_A2.png` | 768×576 | 16×12 | Ground autotiles, 8×4 blocks of 2×3 tiles |
| `Fantasy_Outside_A2_2.png` | 768×576 | 16×12 | Extra ground autotiles |
| `Fantasy_Outside_A3.png` | 768×384 | 16×8 | Building autotiles, 2×2 blocks |
| `Fantasy_Outside_A4.png` | 768×720 | 16×15 | Wall-top / wall-side autotiles |
| `Fantasy_Outside_A5.png` | 384×768 | 8×16 | Regular 48×48 tiles |
| `Fantasy_Outside_B/C/D.png` | 768×768 | 16×16 | Regular object tiles |
| `Fantasy_Roofs.png`, `Fantasy_Roofs_2.png` | 768×768 | 16×16 | Roof pieces |

A1–A4 are autotile blocks, not ready-made 48×48 map tiles. Slicing those sheets on a plain 48×48 grid cuts through the quarter-tile pieces. The shared TileSet therefore uses expanded atlases in `generated/`:

- `grass_autotiles.png`, `dirt_autotiles.png`, `stone_autotiles.png`, `cobble_autotiles.png` from A2
- `water_autotiles.png` from A1 water kind 0, animation frame 0
- `wall_stone_top_autotiles.png` and `wall_stone_side_autotiles.png` from A4 grey stone walls

Each floor/wall-top atlas is 8×6 tiles. Shape `0` is the filled interior, shapes `1–46` are the edge/corner variants, and shape `47` is the isolated tile. Shape `46` is an unused RPG Maker extra; Godot Terrains use the other 47 shapes. Wall-face atlases are 4×4 tiles for the 16 side-matching shapes.

## Editing maps

Paint maps in the editor with `assets/tiles/winlu/winlu_exterior.tres`.

1. Duplicate `scenes/maps/map_template.tscn`.
2. Select a TileMapLayer and open the TileMap panel.
3. Paint **Terrains** for grass, dirt, stone, cobble, water, and walls.
4. Stamp whole trees from the `stamp_tree_*.png` sources, or stamp other props from the A5/B/C/D/Roofs atlases. Maps do not place trees automatically.

The full painting workflow is in `docs/map-painting.md`.

To rebuild the expanded atlases after replacing a source sheet:

```text
python3 tools/expand_winlu_autotiles.py
```

Then rebuild the shared TileSet with:

```text
godot --headless --path . --script res://tools/build_winlu_resources.gd
```

Green and red palette editions live under `editions/`. The commissioned `assets/tiles/summer_forest_atlas.png` is unchanged and unused by this map.
