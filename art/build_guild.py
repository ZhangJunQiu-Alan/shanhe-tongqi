"""Crop and normalize ImageGen originals for the alliance screens."""

import argparse
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageOps

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "art/guild_src"
OUTPUT = ROOT / "client/art/guild"
RESAMPLE = Image.Resampling.LANCZOS
SIZE_LIMIT = 4_000_000

BACKGROUNDS = {
    "hall_seek": (1080, 480),
    "hall_found": (1080, 600),
    "ground": (1080, 1920),
}
SLICES = {
    "card": (256, 256, 40, 40),
    "field": (192, 96, 24, 24),
    "tab": (256, 96, 28, 28),
    "tab_on": (256, 96, 28, 28),
    "btn_red": (256, 112, 32, 32),
    "btn_amber": (256, 112, 32, 32),
    "btn_off": (256, 112, 32, 32),
    "btn_gold": (640, 128, 150, 32),
    "chip": (128, 56, 20, 20),
    "plate": (512, 96, 110, 24),
    "pick": (160, 144, 28, 28),
    "pick_on": (160, 144, 28, 28),
    "panel": (256, 256, 28, 28),
}
ICONS = dict.fromkeys(("back", "search", "filter", "refresh", "radio", "radio_on"), (128, 128))
ICONS.update(knot=(192, 64), dot=(48, 48), tab_tip=(48, 24))
FLAGS = tuple(f"flag_{index}" for index in range(6))
VERTICAL_GRADIENT = {"btn_gold", "btn_red", "btn_amber", "tab_on", "pick_on"}
GLOWING_SLICES = {"tab_on", "pick_on"}


def read(name):
    with Image.open(SOURCE / f"{name}.png") as source:
        return source.copy()


def trim(sprite, cutoff=18):
    sprite = sprite.convert("RGBA")
    bounds = sprite.getchannel("A").point(lambda value: 255 if value >= cutoff else 0).getbbox()
    if bounds is None or bounds == (0, 0, *sprite.size):
        raise ValueError("Expected an isolated, alpha-masked ImageGen sprite")
    return sprite.crop(bounds)


def background(name, size):
    image = ImageOps.fit(read(name).convert("RGB"), size, method=RESAMPLE)
    if name.startswith("hall_"):
        strip = image.crop((0, size[1] - 90, size[0], size[1]))
        t = np.linspace(0, 1, strip.height)[:, None, None]
        weight = t * t * (3 - 2 * t)
        pixels = np.asarray(strip) * (1 - weight) + np.array([18, 13, 10]) * weight
        image.paste(Image.fromarray(np.rint(pixels).astype("uint8")), (0, size[1] - 90))
    return image


def normalize_axis(pixels, margin):
    width = pixels.shape[1]
    middle = np.median(pixels[:, width // 2 - 3:width // 2 + 4], axis=1, keepdims=True)
    x = np.arange(width)
    distance = np.minimum(x, width - x - 1)
    transition = min(10, margin // 2)
    blend = np.clip((distance - margin + transition + 1) / transition, 0, 1)
    blend = blend[None, :, None]
    return pixels * (1 - blend) + middle * blend


def nine_slice(name, width, height, margin_x, margin_y):
    source = trim(read(name))
    resized = source.resize((width - 4, height - 4), RESAMPLE)
    canvas = Image.new("RGBA", (width, height))
    canvas.paste(resized, (2, 2))
    pixels = np.asarray(canvas.convert("RGBa"), dtype=np.float32)
    horizontal = normalize_axis(pixels, margin_x)
    if name in VERTICAL_GRADIENT:
        y = np.arange(height)
        edge = np.minimum(y, height - y - 1)
        blend = (1 - 0.70 * np.clip((edge - 6) / 10, 0, 1))[:, None, None]
        pixels = pixels * (1 - blend) + horizontal * blend
        if name == "btn_gold":
            alpha = pixels[:, :, 3:4] / 255
            center = np.array([193, 151, 82])
            target = np.array([201, 164, 95])
            pixels[:, :, :3] = np.clip(
                (pixels[:, :, :3] - center * alpha) * 0.76 + target * alpha,
                0, 255 * alpha,
            )
    else:
        pixels = horizontal
    if name == "plate":
        # Preserve the pointed ends and centered meanders at their native height.
        normalized = normalize_axis(pixels.transpose(1, 0, 2), margin_y).transpose(1, 0, 2)
        x = np.arange(width)
        distance = np.minimum(x, width - x - 1)
        blend = np.clip((distance - margin_x + 32) / 32, 0, 1)[None, :, None]
        pixels = pixels * (1 - blend) + normalized * blend
    elif name not in VERTICAL_GRADIENT:
        pixels = normalize_axis(pixels.transpose(1, 0, 2), margin_y).transpose(1, 0, 2)
    result = Image.frombytes(
        "RGBa", canvas.size, np.rint(pixels).astype("uint8").tobytes()
    ).convert("RGBA")
    if name in GLOWING_SLICES:
        glow = Image.new("RGBA", result.size, "#e8ae55")
        halo = result.getchannel("A").filter(ImageFilter.GaussianBlur(1.3))
        glow.putalpha(halo.point(lambda value: round(value * 0.27)))
        result = Image.alpha_composite(glow, result)
    return result


def flag_hardware():
    source = trim(read("flag_hardware"), cutoff=32)
    alpha = np.asarray(source.getchannel("A"))
    rod_rows = np.flatnonzero((alpha > 120).sum(axis=1) > 0.75 * source.width)
    if not len(rod_rows):
        raise ValueError("flag_hardware: unable to find horizontal rod")
    rod_y = int(np.median(rod_rows))
    width, height = source.size
    mesh = [
        ((24, 50, 1000, 120), (0, 0, 0, rod_y, width, rod_y, width, 0)),
        ((24, 120, 1000, 600), (0, rod_y, 0, height, width, height, width, rod_y)),
    ]
    scaled = source.transform((1024, 1024), Image.Transform.MESH, mesh, Image.Resampling.BICUBIC)
    return scaled.resize((512, 512), RESAMPLE)


def flag(name, hardware):
    source = trim(read(name), cutoff=64)
    pixels = np.asarray(source)
    alpha = pixels[:, :, 3]
    width, height = source.size
    opaque = alpha > 120
    rod_rows = []
    for y, row in enumerate(opaque[:height // 4]):
        gaps = np.flatnonzero(~row)
        left = gaps[gaps < width // 2]
        right = gaps[gaps >= width // 2]
        start = left[-1] + 1 if len(left) else 0
        end = right[0] if len(right) else width
        if end - start > 0.87 * width:
            rod_rows.append(y)
    if not rod_rows:
        raise ValueError(f"{name}: unable to find horizontal rod")
    first_run = np.split(rod_rows, np.flatnonzero(np.diff(rod_rows) > 2) + 1)[0]
    rod_y = round(float(np.median(first_run)))

    # Select the contiguous gray fabric crossing the center of each sampled row.
    rgb = pixels[:, :, :3].astype(np.int16)
    chroma = rgb.max(axis=2) - rgb.min(axis=2)
    cloth = opaque & (chroma < 35)
    sides = []
    for row in cloth[height * 3 // 10:height * 5 // 10:5]:
        columns = np.flatnonzero(row)
        if len(columns) and row[width // 2]:
            sides.append((columns[0], columns[-1] + 1))
    if not sides:
        raise ValueError(f"{name}: unable to find neutral cloth")
    cloth_left, cloth_right = np.rint(np.median(sides, axis=0)).astype(int)

    light = rgb @ np.array([0.2126, 0.7152, 0.0722])
    gray = np.rint(np.clip(light * 0.82 + 41, 0, 255)).astype(np.uint8)
    corrected = pixels.copy()
    fabric = (chroma < 35) & (np.arange(height)[:, None] > rod_y)
    fabric[:, :cloth_left] = False
    fabric[:, cloth_right:] = False
    corrected[fabric, :3] = gray[fabric, None]
    brass = (chroma >= 35) & (rgb[:, :, 0] > rgb[:, :, 1]) & (rgb[:, :, 1] > rgb[:, :, 2])
    bronze = (light[brass, None] / 155) ** 0.72 * np.array([185, 138, 72])
    corrected[brass, :3] = np.rint(np.clip(bronze, 0, 255)).astype(np.uint8)
    source = Image.fromarray(corrected)

    # Keep the six approved silhouettes and use the same hardware in front of each.
    cloth_top = rod_y + round((height - rod_y) * 18 / 428)
    left_pad = round(cloth_left * 12 / 84)
    right_pad = round((width - cloth_right) * 12 / 84)
    cloth = source.crop((cloth_left - left_pad, cloth_top, cloth_right + right_pad, height))
    cloth = cloth.resize((688, 856), RESAMPLE)
    normalized = Image.new("RGBA", (1024, 1024))
    normalized.paste(cloth, (168, 120))
    return Image.alpha_composite(normalized.resize((512, 512), RESAMPLE), hardware)


def icon(name, size):
    source = trim(read(name))
    inset = 2 if name in ("tab_tip", "dot") else 9
    scaled = ImageOps.contain(source, (size[0] - inset * 2, size[1] - inset * 2), RESAMPLE)
    result = Image.new("RGBA", size)
    result.paste(scaled, ((size[0] - scaled.width) // 2, (size[1] - scaled.height) // 2))
    return result


def save(image, name):
    suffix = "jpg" if name in BACKGROUNDS else "png"
    path = OUTPUT / f"{name}.{suffix}"
    if suffix == "jpg":
        image.save(path, quality=84, optimize=True, progressive=True)
    else:
        image.save(path, optimize=True)
    return path


def stretch(sprite, size, margin_x, margin_y):
    width, height = sprite.size
    source_x = (0, margin_x, width - margin_x, width)
    source_y = (0, margin_y, height - margin_y, height)
    target_x = (0, margin_x, size[0] - margin_x, size[0])
    target_y = (0, margin_y, size[1] - margin_y, size[1])
    result = Image.new("RGBA", size)
    for row in range(3):
        for column in range(3):
            patch = sprite.crop((source_x[column], source_y[row], source_x[column + 1], source_y[row + 1]))
            patch = patch.resize((target_x[column + 1] - target_x[column], target_y[row + 1] - target_y[row]), RESAMPLE)
            result.paste(patch, (target_x[column], target_y[row]))
    return result


def check_sheet(assets, path):
    sheet = Image.new("RGB", (1560, 3400), "#241c17")
    labels = ImageDraw.Draw(sheet)

    def place(label, sprite, x, y, size):
        labels.text((x, y), label, fill="#f0d6a2")
        preview = ImageOps.contain(sprite, size, RESAMPLE).convert("RGBA")
        sheet.paste(preview, (x, y + 19), preview)

    place("hall_seek", assets["hall_seek"], 24, 18, (610, 305))
    place("hall_found", assets["hall_found"], 662, 18, (610, 340))
    place("ground", assets["ground"], 1292, 18, (245, 355))

    overlay = Image.new("RGBA", (512, 512))
    for index, name in enumerate(FLAGS):
        sprite = assets[name]
        place(name, sprite, 24 + index % 3 * 270, 425 + index // 3 * 272, (250, 250))
        layer = sprite.copy()
        layer.putalpha(layer.getchannel("A").point(lambda value: value // 3))
        overlay = Image.alpha_composite(overlay, layer)
    place("All flags, same canvas and centerline", overlay, 830, 425, (512, 512))

    for index, (name, (_, _, margin_x, margin_y)) in enumerate(SLICES.items()):
        x = 24 + index % 2 * 770
        y = 985 + index // 2 * 305
        place(name, assets[name], x, y, (185, 230))
        height = 250 if name in ("card", "panel", "pick", "pick_on") else 168
        if name == "plate":
            height = 96
        size = (896 if name in ("btn_gold", "plate") else 548, height)
        stretched = stretch(assets[name], size, margin_x, margin_y)
        place(f"{name} at {size[0]} x {height}", stretched, x + 195, y, (548, 250))
        if name == "plate":
            taller = stretch(assets[name], (896, 216), margin_x, margin_y)
            place("plate at 896 x 216", taller, x + 195, y + 88, (548, 160))

    for index, name in enumerate(ICONS):
        place(name, assets[name], 24 + index * 169, 3140, (148, 148))

    sheet.crop((0, 0, sheet.width, 3330)).save(path, optimize=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sheet", type=Path, default=SOURCE / "sheet.png")
    args = parser.parse_args()

    OUTPUT.mkdir(parents=True, exist_ok=True)
    assets = {name: background(name, size) for name, size in BACKGROUNDS.items()}
    hardware = flag_hardware()
    assets.update({name: flag(name, hardware) for name in FLAGS})
    assets.update({name: nine_slice(name, *geometry) for name, geometry in SLICES.items()})
    assets.update({name: icon(name, size) for name, size in ICONS.items()})
    paths = [save(image, name) for name, image in assets.items()]
    size = sum(path.stat().st_size for path in paths)
    if size > SIZE_LIMIT:
        raise ValueError(f"Asset size {size:,} bytes exceeds {SIZE_LIMIT:,} bytes")
    check_sheet(assets, args.sheet)
    print(f"{len(paths)} assets, {size:,} bytes, inspection sheet {args.sheet}")


if __name__ == "__main__":
    main()
