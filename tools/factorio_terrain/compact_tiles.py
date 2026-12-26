"""Bake sixteen corner-compatible 32px frames from an opaque 256px material.

BYOND numbers the corner bits SW, SE, NW, NE. For either side of a join the
same ordered pair selects adjacent columns or rows of the same source strip.
Keep the material's local grain unblurred. Share fine detail only in the narrow seam band.
"""
from math import sqrt
from PIL import Image, ImageFilter, ImageStat

TILE = 32
HALF = TILE // 2


def sample(patch, dx, dy):
    # A fixed permutation visits distinct source cells without rotation.
    index = (29 * patch + 11) % 64
    return HALF + (index % 8) * TILE + dx, HALF + (index // 8) * TILE + dy


def interior(t):
    distance = min(t + 0.5, TILE - 0.5 - t)
    u = min(1.0, distance / 14)
    return u * u * (3 - 2 * u)


def corner_tiles(texture):
    """Synthesize RGB frames. All sampling and filtering happens at build time."""
    base = texture.convert("RGB")
    if base.size != (256, 256):
        raise ValueError("Expected a 256 by 256 source")
    mean = ImageStat.Stat(base).mean
    field = base.filter(ImageFilter.GaussianBlur(2.05))
    grain = base.load()
    soft = field.load()
    # 16 centres, four vertical strips, four horizontal strips, two vertices.
    offsets = []
    for index in range(26):
        x, y = sample(index, 0, 0)
        offsets.append(ImageStat.Stat(field.crop((x - 13, y - 13, x + 13, y + 13))).mean)

    frames = [Image.new("RGB", (TILE, TILE)) for _ in range(16)]
    for y in range(TILE):
        for x in range(TILE):
            east, north = int(x >= HALF), int(y < HALF)
            dx, dy = x - TILE * east, y - TILE * (1 - north)
            tx, ty = interior(x), interior(y)
            fx, fy = (x + 0.5) / TILE, 1 - (y + 0.5) / TILE
            weights = ((1-fx)*(1-fy), fx*(1-fy), (1-fx)*fy, fx*fy)
            pixels = []
            for code in range(16):
                bits = [(code >> i) & 1 for i in range(4)]
                vertical = 16 + bits[east] + 2 * bits[east + 2]
                horizontal = 20 + ((code >> (2 * north)) & 3)
                vertex = 24 + bits[2 * north + east]
                center = sample(code, x - HALF, y - HALF)
                sites = (
                    (code, center, tx * ty),
                    (vertical, sample(vertical, dx, y - HALF), (1 - tx) * ty),
                    (horizontal, sample(horizontal, x - HALF, dy), tx * (1 - ty)),
                    (vertex, sample(vertex, dx, dy), (1 - tx) * (1 - ty)),
                )
                # The low-contrast tone is continuous at all four joins.
                tone = sum((2 * b - 1) * w for b, w in zip(bits, weights))
                # Sample contiguous grain across the join as well. Fade to
                # independent grain over three pixels at constant variance.
                margin = min(x, y, TILE - 1 - x, TILE - 1 - y)
                inner = min(1.0, margin / 3)
                seam = 1 - inner
                norm = sqrt(inner ** 2 + seam ** 2 * sum(w*w for _, _, w in sites))
                rgb = []
                for k in range(3):
                    detail = grain[center][k] - soft[center][k]
                    if seam:
                        shared = sum(w * (grain[pos][k] - soft[pos][k]) for _, pos, w in sites)
                        detail = (inner * detail + seam * shared) / norm
                    diffuse = sum(w * (soft[pos][k] - offsets[n][k]) for n, pos, w in sites)
                    rgb.append(round(mean[k] + detail + 1.17 * (diffuse + 4 * tone)))
                pixels.append(rgb)
            # Suppress any common 32px stamp, without averaging away individual grain.
            bias = [0.9 * (mean[k] - sum(p[k] for p in pixels) / 16) for k in range(3)]
            for image, rgb in zip(frames, pixels):
                image.putpixel((x, y), tuple(round(v + d) for v, d in zip(rgb, bias)))
    return frames
