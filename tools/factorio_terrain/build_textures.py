"""Pack tileable, opaque 256px material PNGs into 32px world-space DMI states."""
import sys
from pathlib import Path

from PIL import Image
from compact_tiles import corner_tiles

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from dmi import Dmi

DEST = HERE.parents[1] / "_horizon/icons/turf/open"
TILE = 32
PERIOD = 8
COMPACT_MATERIALS = {"sand_0", "sand_1", "snow_2"}


def period_for(material_id):
    return 4 if material_id in COMPACT_MATERIALS else PERIOD


def pack_texture(atlas, path):
    with Image.open(path) as raw:
        if raw.size != (TILE * PERIOD, TILE * PERIOD):
            raise ValueError(f"{path}: expected a 256x256 PNG")
        image = raw.convert("RGBA")
    if image.getchannel("A").getextrema() != (255, 255):
        raise ValueError(f"{path}: base textures must be opaque")
    period = period_for(path.stem)
    if period != PERIOD:
        for code, frame in enumerate(corner_tiles(image)):
            atlas.state(f"{path.stem}@{code}").frame(frame.convert("RGBA"))
        return
    for phase in range(period * period):
        left = phase % period * TILE
        # PNG starts at the top. In BYOND (1, 1) is the bottom-left cell.
        top = (period - 1 - phase // period) * TILE
        cell = image.crop((left, top, left + TILE, top + TILE))
        atlas.state(f"{path.stem}@{phase}").frame(cell)


def main():
    atlas = Dmi(TILE, TILE)
    for path in sorted((HERE / "textures").glob("*.png")):
        pack_texture(atlas, path)
    if not atlas.states:
        raise ValueError("No textures to pack")
    atlas.to_file(DEST / "terrain_textures.dmi")
    print(f"Packed {len(atlas.states)} terrain frames")


if __name__ == "__main__":
    main()
