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

A1–A4 are autotile blocks, not ready-made 48×48 map tiles. Slicing those sheets on a plain 48×48 grid cuts through the quarter-tile pieces. The overworld therefore uses expanded atlases in `generated/`:

- `grass_autotiles.png`, `dirt_autotiles.png`, `stone_autotiles.png` from A2 kinds 0–2
- `water_autotiles.png` from A1 water kind 0, animation frame 0

Each expanded atlas is 8×6 tiles. Shape `0` is the filled interior, shapes `1–46` are the edge/corner variants, and shape `47` is the isolated tile. `scripts/winlu_autotile.gd` picks the shape from neighboring cells.

A5, B, C, and D can be sliced directly as 48×48 TileSet atlas sources.

## Editing the map

The current overworld is painted in `scripts/world.gd`:

1. Ground is filled with the grass interior tile.
2. Dirt paths, the stone grove, and water are stored as cell dictionaries and autotiled.
3. Trees, rocks, bushes, and the cliff are sprites extracted from `Fantasy_Outside_D.png`.

To rebuild the expanded atlases after replacing a source sheet:

```text
python3 tools/expand_winlu_autotiles.py
```

Green and red palette editions live under `editions/`. The commissioned `assets/tiles/summer_forest_atlas.png` is unchanged and unused by this map.

A5/B/C/D sources are also registered on the runtime TileSet, so extra props can be stamped from those sheets by atlas coordinate.
