from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "art/guild_src"
OUTPUT = ROOT / "client/art/guild"
RESAMPLE = Image.Resampling.LANCZOS
SIZE = 256
SUBJECT_SIZE = 220

ATLASES = {
    "daily": ("help", "donate", "tasks", "shop", "hunt", "store"),
    "records": ("purse", "mail", "invite", "trend", "events", "history"),
    "members": ("recruit", "chat", "keep", "role", "expel", "seat"),
    "resources": ("food", "wood", "stone", "iron", "coin", "points"),
    "holdings": ("tech", "build", "chest", "flag", "farm", "empty"),
    "boss": ("boss",),
}


SPLIT_OFFSETS = {
    ("daily", 1, 2): -24,
    ("records", 1, 1): -72,
    ("records", 1, 2): 26,
}


def normalize(cell, name):
    alpha = cell.getchannel("A")
    bounds = alpha.point(lambda value: 255 if value >= 24 else 0).getbbox()
    if bounds is None:
        raise ValueError(f"{name}: 找不到主体")
    left, top, right, bottom = bounds
    if min(left, top, cell.width - right, cell.height - bottom) < 2:
        raise ValueError(f"{name}: 主体碰到切边")

    cell.putalpha(alpha.point(lambda value: value if value >= 20 else 0))
    item = cell.crop(bounds)
    scale = SUBJECT_SIZE / max(item.size)
    item = item.resize(tuple(round(axis * scale) for axis in item.size), RESAMPLE)
    icon = Image.new("RGBA", (SIZE, SIZE))
    icon.paste(item, ((SIZE - item.width) // 2, (SIZE - item.height) // 2))
    return icon


def build():
    icons = {}
    for atlas_name, names in ATLASES.items():
        with Image.open(SOURCE / f"items_{atlas_name}.png") as original:
            atlas = original.convert("RGBA")
        if atlas.getchannel("A").getextrema()[0] != 0:
            raise ValueError(f"{atlas_name}: 原图没有透明底")
        columns, rows = (3, 2) if len(names) == 6 else (1, 1)
        for index, name in enumerate(names):
            column, row = index % columns, index // columns
            left = column * atlas.width // columns
            right = (column + 1) * atlas.width // columns
            cell = atlas.crop((
                left + SPLIT_OFFSETS.get((atlas_name, row, column), 0),
                row * atlas.height // rows,
                right + SPLIT_OFFSETS.get((atlas_name, row, column + 1), 0),
                (row + 1) * atlas.height // rows,
            ))
            icons[name] = normalize(cell, name)
    return icons


def save_sheet(icons):
    columns = 6
    stride = 112
    sheet = Image.new("RGBA", (columns * stride, 6 * stride), "#211b16")
    for index, icon in enumerate(icons.values()):
        x, y = index % columns * stride + 8, index // columns * stride + 8
        sheet.alpha_composite(icon.resize((96, 96), RESAMPLE), (x, y))
    sheet.alpha_composite(icons["points"].resize((40, 40), RESAMPLE), (stride + 36, 5 * stride + 36))
    sheet.convert("RGB").save(SOURCE / "sheet_items.png")


if __name__ == "__main__":
    icons = build()
    for name, icon in icons.items():
        icon.save(OUTPUT / f"i_{name}.png", optimize=True)
    save_sheet(icons)
