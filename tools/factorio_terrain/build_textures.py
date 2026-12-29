"""Pack tileable, opaque 256px material PNGs into 32px world-space DMI states."""
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageFilter, ImageStat

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from dmi import Dmi

DEST = HERE.parents[1] / "_horizon/icons/turf/open"
TILE = 32
PERIOD = 8


def prepare_red_sand(image):
    """Keep the same borders when the sheet shifts by half its size on both axes."""
    # Soften repeating dark patches without blurring the sand grain. Wrap at the sheet edges.
    light = image.convert("L")
    size = image.width
    padding = 32
    padded = Image.new("L", (size + 2 * padding,) * 2)
    offsets = (padding - size, padding, padding + size)
    for x in offsets:
        for y in offsets:
            padded.paste(light, (x, y))
    tone = padded.filter(ImageFilter.GaussianBlur(10)).crop((padding, padding, size + padding, size + padding))
    mean = ImageStat.Stat(light).mean[0]
    correction = tone.point(lambda value: 128 + (value - mean) * 0.75)
    image = ImageChops.subtract(image.convert("RGB"), correction.convert("RGB"), offset=128).convert("RGBA")

    half = size // 2
    shifted = ImageChops.offset(image, half, half)
    # Feather eight pixels on either side of the middle and outer cuts.
    fade = Image.new("L", (size, 1))
    fade.putdata([max(0, 255 - 32 * min(i, half - 1 - i)) for i in range(half)] * 2)
    vertical = fade.resize(image.size)
    cuts = ImageChops.lighter(vertical, vertical.transpose(Image.Transpose.TRANSPOSE))
    return Image.composite(Image.blend(image, shifted, 0.5), image, cuts)


def pack_texture(atlas, path):
    with Image.open(path) as raw:
        if raw.size != (TILE * PERIOD, TILE * PERIOD):
            raise ValueError(f"{path}: expected a 256x256 PNG")
        image = raw.convert("RGBA")
    if image.getchannel("A").getextrema() != (255, 255):
        raise ValueError(f"{path}: base textures must be opaque")
    if path.stem == "sand_0":
        image = prepare_red_sand(image)
    for phase in range(PERIOD * PERIOD):
        left = phase % PERIOD * TILE
        # PNG starts at the top. In BYOND (1, 1) is the bottom-left cell.
        top = (PERIOD - 1 - phase // PERIOD) * TILE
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
