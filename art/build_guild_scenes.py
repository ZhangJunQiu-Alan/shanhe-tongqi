from io import BytesIO
from pathlib import Path

from PIL import Image, ImageOps


SOURCES = Path(__file__).resolve().with_name("guild_src")
OUTPUT = SOURCES.parent.parent / "client" / "art" / "guild"
PAGE = "#120d0a"
STRIP = "#2a1f17"
LIMIT = 150_000


def read_source(name):
    with Image.open(SOURCES / f"scene_{name}.png") as source:
        return source.convert("RGB")


def panel(source, columns, rows, index):
    width, height = source.size
    col, row = index % columns, index // columns
    # 内部切线留出三像素，避免相邻画面渗边。
    return source.crop((
        round(col * width / columns) + (3 if col else 0),
        round(row * height / rows) + (3 if row else 0),
        round((col + 1) * width / columns) - (3 if col + 1 < columns else 0),
        round((row + 1) * height / rows) - (3 if row + 1 < rows else 0),
    ))


def fade(painting, color, pixels, *, top=False):
    length = painting.height if top else painting.width
    ramp = Image.new("L", (length, 1))
    weights = []
    for position in range(length):
        t = min(1, position / (pixels - 1))
        weights.append(round(255 * t * t * (3 - 2 * t)))
    ramp.putdata(weights)
    if top:
        ramp = ramp.transpose(Image.Transpose.ROTATE_270)
    mask = ramp.resize(painting.size, Image.Resampling.NEAREST)
    return Image.composite(painting, Image.new("RGB", painting.size, color), mask)


def save_jpg(name, painting):
    for quality in range(95, 39, -1):
        encoded = BytesIO()
        painting.save(encoded, "JPEG", quality=quality, optimize=True)
        if encoded.tell() <= LIMIT:
            target = OUTPUT / f"{name}.jpg"
            target.write_bytes(encoded.getbuffer())
            return target
    raise ValueError(f"{name} 超过 {LIMIT} 字节")


def build():
    halls = read_source("halls")
    desks = read_source("desks")
    cities = read_source("cities")
    history = read_source("history")
    events = read_source("events")
    event_details = read_source("event_details")
    assets = [
        ("s_hall", panel(halls, 1, 3, 0), (1080, 420), (.80, .5)),
        ("s_desk", panel(desks, 1, 3, 0), (1080, 300), (.5, .08)),
        ("s_store", panel(halls, 1, 3, 1), (1080, 420), (.15, .5)),
        ("s_camp", panel(desks, 1, 3, 1), (1080, 320), (.5, .7)),
        ("s_season", panel(halls, 1, 3, 2), (1080, 420), (.65, .5)),
        ("f_wall", panel(history, 2, 2, 0), (1080, 560), (1, .65)),
        ("f_desk", panel(desks, 1, 3, 2), (1080, 260), (.5, 1)),
        ("c_own", panel(cities, 2, 2, 0), (640, 400), (.5, .45)),
        ("c_other", panel(cities, 2, 2, 1), (640, 400), (.5, .55)),
        ("c_pass", panel(cities, 2, 2, 2), (640, 400), (.5, .5)),
        ("c_siege", panel(cities, 2, 2, 3), (640, 640), (.5, .5)),
        ("m_boss", read_source("boss"), (1080, 600), (.5, .5)),
    ]
    events_names = ("city", "pass", "settle", "member", "role", "build", "war")
    event_overrides = {
        "city": panel(event_details, 1, 2, 0),
        "role": panel(event_details, 1, 2, 1),
    }
    for index, name in enumerate(events_names):
        if name in event_overrides:
            assets.append((f"e_{name}", event_overrides[name], (640, 260), (.5, .5)))
        else:
            assets.append((f"e_{name}", panel(events, 2, 4, index), (640, 260), (.95, .5)))
    for index in range(3):
        assets.append((f"h_{index}", panel(history, 2, 2, index + 1), (640, 320), (.55, .5)))

    paths = []
    for name, source, size, center in assets:
        painting = ImageOps.fit(source, size, Image.Resampling.LANCZOS, centering=center)
        if name == "f_wall":
            painting = fade(painting, PAGE, 200, top=True)
        elif name == "f_desk":
            painting = fade(painting, PAGE, 95, top=True)
        elif name.startswith("e_"):
            painting = fade(painting, STRIP, round(painting.width * .45))
        elif name.startswith("h_"):
            painting = fade(painting, PAGE, round(painting.width * .45))
        paths.append(save_jpg(name, painting))

    columns = 3
    cell_width, cell_height = 360, 216
    rows = (len(paths) + columns - 1) // columns
    sheet = Image.new("RGB", (columns * cell_width, rows * cell_height), PAGE)
    for index, path in enumerate(paths):
        with Image.open(path) as jpeg:
            preview = jpeg.copy()
        preview.thumbnail((cell_width - 16, cell_height - 16), Image.Resampling.LANCZOS)
        x = (index % columns) * cell_width + (cell_width - preview.width) // 2
        y = (index // columns) * cell_height + (cell_height - preview.height) // 2
        sheet.paste(preview, (x, y))
    sheet.save(SOURCES / "sheet_scenes.png", optimize=True)


if __name__ == "__main__":
    build()
