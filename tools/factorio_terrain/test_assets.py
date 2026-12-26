"""Offline regression tests for the shipped atlases and the public PNG inputs."""
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import build_masks
from compact_tiles import corner_tiles
from build_masks import PROFILES, build_mask, canonical
from build_textures import DEST, HERE, period_for, TILE, Dmi, Image, pack_texture


class TerrainAssets(unittest.TestCase):
    def test_world_atlas(self):
        atlas = Dmi.from_file(DEST / "terrain_textures.dmi")
        self.assertEqual((atlas.width, atlas.height), (32, 32))
        inputs = sorted((HERE / "textures").glob("*.png"))
        self.assertTrue(inputs)
        self.assertEqual(len(atlas.states), sum(period_for(p.stem)**2 for p in inputs))
        for path in inputs:
            with Image.open(path) as src:
                original = src.convert("RGBA")
            self.assertEqual(original.size, (256, 256))
            self.assertEqual(original.getchannel("A").getextrema(), (255, 255))
            period = period_for(path.stem)
            if path.stem in ("sand_0", "sand_1", "snow_2"):
                self.assertEqual(period, 4)
                for code, frame in enumerate(corner_tiles(original)):
                    state = atlas.get_state(f"{path.stem}@{code}")
                    self.assertEqual((state.dirs, state.framecount), (1, 1))
                    self.assertEqual(state.frames[0].tobytes(), frame.convert("RGBA").tobytes())
                continue
            else:
                self.assertEqual(period, 8)
            for y in range(period):
                for x in range(period):
                    state = atlas.get_state(f"{path.stem}@{x + y * period}")
                    self.assertEqual((state.dirs, state.framecount), (1, 1))
                    left, top = x * TILE, (period - y - 1) * TILE
                    frame = original.crop((left, top, left + TILE, top + TILE))
                    self.assertEqual(frame.tobytes(), state.frames[0].tobytes(), state.name)

    def test_compact_joins(self):
        # Every legal pair has the same two labels along its shared side.
        # Individual grains should vary, but no coherent brightness step is allowed.
        atlas = Dmi.from_file(DEST / "terrain_textures.dmi")
        for name in ("sand_0", "sand_1", "snow_2"):
            tiles = [atlas.get_state(f"{name}@{i}").frames[0].convert("L") for i in range(16)]
            self.assertEqual(len({t.tobytes() for t in tiles}), 16)
            for vertical in (False, True):
                steps = []
                for a, left in enumerate(tiles):
                    for b, right in enumerate(tiles):
                        if vertical:
                            if a >> 2 != b & 3:
                                continue
                            pairs = [(left.getpixel((i, 0)), right.getpixel((i, 31))) for i in range(32)]
                        else:
                            if (a >> 1) & 5 != b & 5:
                                continue
                            pairs = [(left.getpixel((31, i)), right.getpixel((0, i))) for i in range(32)]
                        steps.append(abs(sum(p - q for p, q in pairs)) / 32)
                self.assertEqual(len(steps), 64)
                self.assertLess(max(steps), 1.75, name)

    def test_original_snow_frames(self):
        atlas = Dmi.from_file(DEST / "terrain_textures.dmi")
        with Image.open(HERE / "textures" / "snow_1.png") as original:
            snow = original.convert("RGBA")
        for i in range(64):
            state = atlas.get_state(f"snow_1@{i}")
            x, y = 32 * (i % 8), 32 * (7 - i // 8)
            self.assertEqual(state.frames[0].tobytes(), snow.crop((x, y, x + 32, y + 32)).tobytes())
        self.assertEqual(period_for("other_world_texture"), 8)

    def test_profiles(self):
        atlas = Dmi.from_file(DEST / "terrain_transition_masks.dmi")
        shapes = {canonical(mask) for mask in range(256)}
        self.assertEqual(len(shapes), 47)
        self.assertEqual(len(atlas.states), len(shapes) * len(PROFILES))
        for name, profile in PROFILES.items():
            for shape in shapes:
                self.assertEqual(canonical(shape), shape)
                frame = atlas.get_state(f"{name}_{shape}").frames[0]
                self.assertEqual(frame.tobytes(), build_mask(name, shape, profile).tobytes())
                self.assertEqual(frame.size, (32, 32))
                self.assertEqual(bool(frame.getchannel("A").getbbox()), bool(shape))

    def test_mask_seams(self):
        atlas = Dmi.from_file(DEST / "terrain_transition_masks.dmi")
        for name in PROFILES:
            def edge(shape, box):
                frame = atlas.get_state(f"{name}_{shape}").frames[0]
                return frame.getchannel("A").crop(box).tobytes()

            # An east-west boundary may be touched by a side or an isolated corner.
            for left, right in ((1, 1), (1, 128), (16, 1), (2, 64), (32, 2)):
                self.assertEqual(edge(left, (31, 0, 32, 32)), edge(right, (0, 0, 1, 32)), name)
            for top, bottom in ((4, 4), (4, 16), (32, 4), (8, 128), (64, 8)):
                self.assertEqual(edge(top, (0, 31, 32, 32)), edge(bottom, (0, 0, 32, 1)), name)

    def test_override_and_invalid_sources(self):
        with tempfile.TemporaryDirectory() as temp, patch.object(build_masks, "HERE", Path(temp)):
            folder = Path(temp, "masks", "artist")
            folder.mkdir(parents=True)
            custom = Image.new("L", (32, 32), 0)
            custom.putpixel((12, 0), 173)
            custom.save(folder / "1.png")
            self.assertEqual(build_mask("artist", 1, None).getchannel("A").tobytes(), custom.tobytes())
            for size in (32, 256):
                png = Path(temp, "bad.png")
                Image.new("RGBA", (size, size), (0, 0, 0, 0)).save(png)
                with self.assertRaises(ValueError):
                    pack_texture(Dmi(32, 32), png)


if __name__ == "__main__":
    unittest.main()
