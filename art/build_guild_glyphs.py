from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageOps

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "art/guild_src"
OUTPUT = ROOT / "client/art/guild"
RESAMPLE = Image.Resampling.LANCZOS

NAV = "nav_home nav_people nav_grow nav_arms nav_season".split()
ACTIONS = """
g_gear g_edit g_send g_person g_group
g_clock g_hourglass g_swords g_shield g_castle
g_next g_down g_plus g_minus g_check
g_lock g_info g_gift g_pin g_horn
""".split()
MEDALS = "medal_1 medal_2 medal_3 wreath_l".split()
SMALL_MARKS = {"g_next", "g_down", "g_plus", "g_minus", "g_check"}

FRAMES = {
    "btn_dark": (256, 112, 32, 32),
    "nav_on": (216, 160, 24, 24),
    "ribbon": (192, 56, 28, 12),
    "row_on": (256, 96, 28, 28),
    "panel_red": (256, 192, 32, 32),
    "popup": (384, 384, 48, 48),
    "bar_bg": (128, 28, 16, 8),
    "bar_fill": (128, 28, 16, 8),
    "chip_green": (128, 56, 20, 20),
}
CHIPS = dict.fromkeys(
    ("chip_amber", "chip_blue", "chip_gray", "chip_red"), (128, 56, 20, 20)
)


def grid(atlas, names, xs, ys):
    with Image.open(SOURCE / f"glyph_{atlas}.png") as source:
        boxes = [
            (left, top, right, bottom)
            for top, bottom in zip(ys, ys[1:])
            for left, right in zip(xs, xs[1:])
        ]
        return {
            name: extract(source.crop(box))
            for name, box in zip(names, boxes, strict=True)
        }


def extract(tile):
    alpha = tile.getchannel("A")
    solid = alpha.point(lambda value: 255 if value >= 96 else 0)
    # Retain antialiasing next to the painted silhouette.
    nearby = solid.filter(ImageFilter.MaxFilter(5))
    clean = np.minimum(np.asarray(alpha), np.asarray(nearby))
    clean = Image.fromarray(clean)
    bounds = clean.getbbox()
    if not bounds:
        raise ValueError("ImageGen 裁切区域缺少素材")
    tile.putalpha(clean)
    return tile.crop(bounds)


def icon(sprite, extent=80):
    sprite = ImageOps.contain(sprite, (extent, extent), RESAMPLE)
    canvas = Image.new("RGBA", (96, 96))
    canvas.paste(sprite, ((96 - sprite.width) // 2, (96 - sprite.height) // 2))
    return canvas


def normalize_axis(pixels, margin, transition=3):
    width = pixels.shape[1]
    center = width // 2
    strip = np.median(pixels[:, center - 2:center + 3], axis=1, keepdims=True)
    distance = np.minimum(np.arange(width), np.arange(width)[::-1])
    blend = np.clip((distance - margin + transition + 1) / transition, 0, 1)[None, :, None]
    return pixels * (1 - blend) + strip * blend


def frame(sprite, geometry, source_margins=None):
    width, height, mx, my = geometry
    bar = height == 28
    if source_margins:
        inset_y = my - 1 if bar else my - 3
        sprite = stretch(sprite, (width - 2, height - 2), source_margins, (mx - 3, inset_y))
    else:
        sprite = sprite.resize((width - 2, height - 2), RESAMPLE)
    canvas = Image.new("RGBA", (width, height))
    canvas.paste(sprite, (1, 1))
    pixels = np.asarray(canvas.convert("RGBa"), dtype=np.float32)
    pixels = normalize_axis(pixels, mx)
    pixels = normalize_axis(pixels.transpose(1, 0, 2), my, 1 if bar else 3).transpose(1, 0, 2)
    return Image.frombytes("RGBa", canvas.size, np.rint(pixels).astype("uint8").tobytes()).convert("RGBA")


def stretch(sprite, size, margins, target_margins=None):
    mx, my = margins
    tx, ty = target_margins or margins
    xs = (0, mx, sprite.width - mx, sprite.width)
    ys = (0, my, sprite.height - my, sprite.height)
    widths = (0, tx, size[0] - tx, size[0])
    heights = (0, ty, size[1] - ty, size[1])
    result = Image.new("RGBA", size)
    for row in range(3):
        for col in range(3):
            patch = sprite.crop((xs[col], ys[row], xs[col + 1], ys[row + 1]))
            patch = patch.resize((widths[col + 1] - widths[col], heights[row + 1] - heights[row]), RESAMPLE)
            result.paste(patch, (widths[col], heights[row]))
    return result


def sheet(icons, frames):
    canvas = Image.new("RGB", (1344, 2060), "#211b16")
    labels = ImageDraw.Draw(canvas)
    for index, (name, sprite) in enumerate(icons.items()):
        x = 18 + index % 10 * 132
        y = 14 + index // 10 * 152
        labels.text((x, y), name, fill="#f0e0c2")
        canvas.paste(sprite, (x, y + 16), sprite)
        preview = sprite.resize((40, 40), RESAMPLE)
        canvas.paste(preview, (x + 86, y + 41), preview)
    for index, (name, sprite) in enumerate(frames.items()):
        x = 18 + index % 3 * 442
        y = (489, 773, 1225, 1509, 1793)[index // 3]
        w, h, mx, my = (FRAMES | CHIPS)[name]
        sizes = ((400, 420 if name == "popup" else h), (248, h + 24))
        labels.text((x, y), f"{name}  {w}x{h}  {mx}/{my}", fill="#f0e0c2")
        for preview_index, size in enumerate(sizes if h <= 112 else sizes[:1]):
            preview = stretch(sprite, size, (mx, my))
            canvas.paste(preview, (x, y + 19 + preview_index * (h + 8)), preview)
    canvas.save(SOURCE / "sheet_glyphs.png", optimize=True)


def main():
    icon_sources = grid("nav", NAV, (0, 495, 960, 1280, 1730, 2172), (0, 724))
    icon_sources.update(grid("actions", ACTIONS, (0, 260, 500, 755, 973, 1254), (0, 360, 650, 900, 1254)))
    with Image.open(SOURCE / "glyph_horn.png") as horn:
        icon_sources["g_horn"] = extract(horn.convert("RGBA"))
    icon_sources.update(grid("medals", MEDALS, (0, 588, 1168, 1755, 2172), (0, 724)))
    icons = {name: icon(sprite, 65 if name in SMALL_MARKS else 80) for name, sprite in icon_sources.items()}
    icons["wreath_r"] = ImageOps.mirror(icons["wreath_l"])

    frame_sources = grid("frames", FRAMES, (0, 530, 1005, 1536), (0, 350, 700, 1024))
    frame_sources.update(grid("chips", CHIPS, (0, 768, 1536), (0, 512, 1024)))
    source_margins = {
        "popup": (45, 45),
        "ribbon": (37, 33),
        "bar_bg": (34, 21),
        "bar_fill": (34, 21),
    }
    frames = {
        name: frame(sprite, (FRAMES | CHIPS)[name], source_margins.get(name))
        for name, sprite in frame_sources.items()
    }
    for name, sprite in (icons | frames).items():
        sprite.save(OUTPUT / f"{name}.png", optimize=True)
    sheet(icons, frames)
    print(f"{len(icons)} 个图标，{len(frames)} 张九宫格贴图")


if __name__ == "__main__":
    main()
