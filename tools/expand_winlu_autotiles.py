#!/usr/bin/env python3
"""Expand Winlu RPG Maker autotile blocks into Godot-ready 48x48 atlases.

A1/A2/A4 sheets store each material as quarter-tile blocks. Godot TileMaps need
finished 48x48 tiles, so this script assembles the 48 RPG Maker floor/wall-top
shapes (0-47) and the 16 wall-side shapes (0-15) used by TileSet Terrains.
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
TILESET_DIR = ROOT / "assets/tiles/winlu/tilesets"
CHARACTER_DIR = ROOT / "assets/tiles/winlu/characters"
OUT_DIR = ROOT / "assets/tiles/winlu/generated"

TILE = 48
QUARTER = 24

# RPG Maker MV/MZ FLOOR_AUTOTILE_TABLE. Each entry is TL, TR, BL, BR quarter coords
# relative to the 4x6 quarter-tile autotile block.
FLOOR_AUTOTILE_TABLE = [
    [[2, 4], [1, 4], [2, 3], [1, 3]],
    [[2, 0], [1, 4], [2, 3], [1, 3]],
    [[2, 4], [3, 0], [2, 3], [1, 3]],
    [[2, 0], [3, 0], [2, 3], [1, 3]],
    [[2, 4], [1, 4], [2, 3], [3, 1]],
    [[2, 0], [1, 4], [2, 3], [3, 1]],
    [[2, 4], [3, 0], [2, 3], [3, 1]],
    [[2, 0], [3, 0], [2, 3], [3, 1]],
    [[2, 4], [1, 4], [2, 1], [1, 3]],
    [[2, 0], [1, 4], [2, 1], [1, 3]],
    [[2, 4], [3, 0], [2, 1], [1, 3]],
    [[2, 0], [3, 0], [2, 1], [1, 3]],
    [[2, 4], [1, 4], [2, 1], [3, 1]],
    [[2, 0], [1, 4], [2, 1], [3, 1]],
    [[2, 4], [3, 0], [2, 1], [3, 1]],
    [[2, 0], [3, 0], [2, 1], [3, 1]],
    [[0, 4], [1, 4], [0, 3], [1, 3]],
    [[0, 4], [3, 0], [0, 3], [1, 3]],
    [[0, 4], [1, 4], [0, 3], [3, 1]],
    [[0, 4], [3, 0], [0, 3], [3, 1]],
    [[2, 2], [1, 2], [2, 3], [1, 3]],
    [[2, 2], [1, 2], [2, 3], [3, 1]],
    [[2, 2], [1, 2], [2, 1], [1, 3]],
    [[2, 2], [1, 2], [2, 1], [3, 1]],
    [[2, 4], [3, 4], [2, 3], [3, 3]],
    [[2, 4], [3, 4], [2, 1], [3, 3]],
    [[2, 0], [3, 4], [2, 3], [3, 3]],
    [[2, 0], [3, 4], [2, 1], [3, 3]],
    [[2, 4], [1, 4], [2, 5], [1, 5]],
    [[2, 0], [1, 4], [2, 5], [1, 5]],
    [[2, 4], [3, 0], [2, 5], [1, 5]],
    [[2, 0], [3, 0], [2, 5], [1, 5]],
    [[0, 4], [3, 4], [0, 3], [3, 3]],
    [[2, 2], [1, 2], [2, 5], [1, 5]],
    [[0, 2], [1, 2], [0, 3], [1, 3]],
    [[0, 2], [1, 2], [0, 3], [3, 1]],
    [[2, 2], [3, 2], [2, 3], [3, 3]],
    [[2, 2], [3, 2], [2, 1], [3, 3]],
    [[2, 4], [3, 4], [2, 5], [3, 5]],
    [[2, 0], [3, 4], [2, 5], [3, 5]],
    [[0, 4], [1, 4], [0, 5], [1, 5]],
    [[0, 4], [3, 0], [0, 5], [1, 5]],
    [[0, 2], [3, 2], [0, 3], [3, 3]],
    [[0, 2], [1, 2], [0, 5], [1, 5]],
    [[0, 4], [3, 4], [0, 5], [3, 5]],
    [[2, 2], [3, 2], [2, 5], [3, 5]],
    [[0, 2], [3, 2], [0, 5], [3, 5]],
    [[0, 0], [1, 0], [0, 1], [1, 1]],
]

# RPG Maker MV/MZ WALL_AUTOTILE_TABLE. Each entry is TL, TR, BL, BR quarter coords
# relative to the 4x4 quarter-tile wall-side block.
WALL_AUTOTILE_TABLE = [
    [[2, 2], [1, 2], [2, 1], [1, 1]],
    [[0, 2], [1, 2], [0, 1], [1, 1]],
    [[2, 0], [1, 0], [2, 1], [1, 1]],
    [[0, 0], [1, 0], [0, 1], [1, 1]],
    [[2, 2], [3, 2], [2, 1], [3, 1]],
    [[0, 2], [3, 2], [0, 1], [3, 1]],
    [[2, 0], [3, 0], [2, 1], [3, 1]],
    [[0, 0], [3, 0], [0, 1], [3, 1]],
    [[2, 2], [1, 2], [2, 3], [1, 3]],
    [[0, 2], [1, 2], [0, 3], [1, 3]],
    [[2, 0], [1, 0], [2, 3], [1, 3]],
    [[0, 0], [1, 0], [0, 3], [1, 3]],
    [[2, 2], [3, 2], [2, 3], [3, 3]],
    [[0, 2], [3, 2], [0, 3], [3, 3]],
    [[2, 0], [3, 0], [2, 3], [3, 3]],
    [[0, 0], [3, 0], [0, 3], [3, 3]],
]


def compose_quarters(
    sheet: Image.Image,
    origin_qx: int,
    origin_qy: int,
    quarters: list[list[int]],
) -> Image.Image:
    tile = Image.new("RGBA", (TILE, TILE))
    for index, (qx, qy) in enumerate(quarters):
        src_x = (origin_qx + qx) * QUARTER
        src_y = (origin_qy + qy) * QUARTER
        quarter = sheet.crop((src_x, src_y, src_x + QUARTER, src_y + QUARTER))
        tile.paste(quarter, ((index % 2) * QUARTER, (index // 2) * QUARTER))
    return tile


def compose_shape(sheet: Image.Image, origin_qx: int, origin_qy: int, shape: int) -> Image.Image:
    return compose_quarters(sheet, origin_qx, origin_qy, FLOOR_AUTOTILE_TABLE[shape])


def write_shape_atlas(sheet: Image.Image, origin_qx: int, origin_qy: int, dest: Path) -> None:
    atlas = Image.new("RGBA", (8 * TILE, 6 * TILE))
    for shape in range(48):
        tile = compose_shape(sheet, origin_qx, origin_qy, shape)
        atlas.paste(tile, ((shape % 8) * TILE, (shape // 8) * TILE))
    dest.parent.mkdir(parents=True, exist_ok=True)
    atlas.save(dest)
    print(f"wrote {dest.relative_to(ROOT)} {atlas.size}")


def write_wall_atlas(sheet: Image.Image, origin_qx: int, origin_qy: int, dest: Path) -> None:
    atlas = Image.new("RGBA", (4 * TILE, 4 * TILE))
    for shape in range(16):
        tile = compose_quarters(sheet, origin_qx, origin_qy, WALL_AUTOTILE_TABLE[shape])
        atlas.paste(tile, ((shape % 4) * TILE, (shape // 4) * TILE))
    dest.parent.mkdir(parents=True, exist_ok=True)
    atlas.save(dest)
    print(f"wrote {dest.relative_to(ROOT)} {atlas.size}")


def write_tree_stamp(sheet: Image.Image, cell: tuple[int, int], dest: Path) -> None:
    # !$Big_Trees sheets store each tree in a 192x288 character cell.
    cell_w, cell_h = 192, 288
    left = cell[0] * cell_w
    top = cell[1] * cell_h
    region = sheet.crop((left, top, left + cell_w, top + cell_h))
    bbox = region.getbbox()
    if bbox is None:
        raise ValueError(f"empty tree cell {cell} for {dest}")
    trimmed = region.crop(bbox)
    stamp_w = ((trimmed.width + TILE - 1) // TILE) * TILE
    stamp_h = ((trimmed.height + TILE - 1) // TILE) * TILE
    canvas = Image.new("RGBA", (stamp_w, stamp_h))
    paste_x = (stamp_w - trimmed.width) // 2
    paste_y = stamp_h - trimmed.height
    canvas.paste(trimmed, (paste_x, paste_y), trimmed)
    dest.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(dest)
    print(f"wrote {dest.relative_to(ROOT)} {canvas.size}")


def stamp_tiles(sheet: Image.Image, cells: list[tuple[int, int]], dest: Path) -> None:
    if not cells:
        raise ValueError(f"no cells for {dest}")
    min_x = min(x for x, _ in cells)
    min_y = min(y for _, y in cells)
    max_x = max(x for x, _ in cells)
    max_y = max(y for _, y in cells)
    canvas = Image.new("RGBA", ((max_x - min_x + 1) * TILE, (max_y - min_y + 1) * TILE))
    for x, y in cells:
        tile = sheet.crop((x * TILE, y * TILE, (x + 1) * TILE, (y + 1) * TILE))
        canvas.paste(tile, ((x - min_x) * TILE, (y - min_y) * TILE), tile)
    dest.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(dest)
    print(f"wrote {dest.relative_to(ROOT)} {canvas.size}")


def main() -> None:
    a1 = Image.open(TILESET_DIR / "Fantasy_Outside_A1.png").convert("RGBA")
    a2 = Image.open(TILESET_DIR / "Fantasy_Outside_A2.png").convert("RGBA")
    a4 = Image.open(TILESET_DIR / "Fantasy_Outside_A4.png").convert("RGBA")
    d_sheet = Image.open(TILESET_DIR / "Fantasy_Outside_D.png").convert("RGBA")
    big_trees = Image.open(CHARACTER_DIR / "!$Big_Trees_NoShadow.png").convert("RGBA")

    # A2 kinds are 8 columns x 4 rows of 2x3 tile blocks.
    write_shape_atlas(a2, 0, 0, OUT_DIR / "grass_autotiles.png")
    write_shape_atlas(a2, 4, 0, OUT_DIR / "dirt_autotiles.png")
    write_shape_atlas(a2, 8, 0, OUT_DIR / "stone_autotiles.png")
    write_shape_atlas(a2, 12, 0, OUT_DIR / "cobble_autotiles.png")
    # A1 water kind 0, animation frame 0 occupies the top-left 2x3 block.
    write_shape_atlas(a1, 0, 0, OUT_DIR / "water_autotiles.png")
    # A4 band 1 wall-top kind 2 is grey stone; band 0 wall-side kind 2 is the matching cliff face.
    write_shape_atlas(a4, 8, 10, OUT_DIR / "wall_stone_top_autotiles.png")
    write_wall_atlas(a4, 8, 6, OUT_DIR / "wall_stone_side_autotiles.png")

    # Clean whole-tree stamps for editor placement. Bottom-aligned and padded to 48px.
    write_tree_stamp(big_trees, (2, 1), OUT_DIR / "stamp_tree_oak.png")
    write_tree_stamp(big_trees, (2, 0), OUT_DIR / "stamp_tree_pine.png")
    write_tree_stamp(big_trees, (0, 1), OUT_DIR / "stamp_tree_round.png")
    write_tree_stamp(big_trees, (1, 0), OUT_DIR / "stamp_tree_small.png")

    stamp_tiles(
        d_sheet,
        [(x, y) for y in range(5) for x in range(3)],
        OUT_DIR / "tree_oak_a.png",
    )
    stamp_tiles(
        d_sheet,
        [(x, y) for y in range(2, 5) for x in range(3, 7)]
        + [(x, y) for y in range(5, 7) for x in range(4, 7)],
        OUT_DIR / "tree_oak_b.png",
    )
    stamp_tiles(
        d_sheet,
        [(x, y) for y in range(8, 14) for x in range(5, 8)],
        OUT_DIR / "tree_pine.png",
    )
    stamp_tiles(d_sheet, [(9, 7), (10, 7), (11, 7)], OUT_DIR / "bush.png")
    stamp_tiles(d_sheet, [(8, 5), (9, 5), (10, 5), (8, 6), (9, 6), (10, 6)], OUT_DIR / "rock.png")
    stamp_tiles(
        d_sheet,
        [(x, y) for y in range(3) for x in range(8, 12)],
        OUT_DIR / "cliff.png",
    )


if __name__ == "__main__":
    main()
