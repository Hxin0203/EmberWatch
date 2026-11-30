"""Compose the camera review sheet from untouched Godot frames and projected bounds."""

import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


folder = Path(__file__).resolve().parents[1] / "output" / "camera"
run = json.loads((folder / "run_1080.json").read_text(encoding="utf-8"))
if run["failures"]:
    raise SystemExit("Resolve the Godot camera review failures before composing this sheet.")

font_file = next((p for p in (
    Path("C:/Windows/Fonts/msyh.ttc"),
    Path("/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"),
) if p.is_file()), None)
font = ImageFont.truetype(str(font_file), 23) if font_file else ImageFont.load_default(size=23)
labels = ("实机全景", "守灯人 · 原尺寸", "箭塔 · 原尺寸") if font_file else (
    "Full frame", "Keeper at 1:1", "Watchtower at 1:1",
)
columns = (24, 744, 1016)
sheet = Image.new("RGB", (1392, 1416), "#192324")
draw = ImageDraw.Draw(sheet)


def detail(frame, rect, width):
    x, y, w, h = rect
    left = round(x + w / 2 - width / 2)
    top = round(y + h / 2 - 396 / 2)
    return frame.crop((left, top, left + width, top + 396))


for index, view in enumerate(run["presets"]):
    pitch = round(view["degrees"])
    y = 20 + 464 * index
    texts = (f"{'ABC'[index]}   {pitch}°     {labels[0]}", labels[1], labels[2])
    for x, label in zip(columns, texts):
        draw.text((x, y), label, font=font, fill="#f0dfc2")
    with Image.open(folder / f"preset_{pitch}.png") as frame:
        if list(frame.size) != run["resolution"]:
            raise ValueError(f"Unexpected frame size for {pitch} degrees: {frame.size}")
        sheet.paste(frame.resize((704, 396), Image.Resampling.LANCZOS), (columns[0], y + 40))
        sheet.paste(detail(frame, view["hero_px"], 256), (columns[1], y + 40))
        sheet.paste(detail(frame, view["tower_px"], 352), (columns[2], y + 40))

sheet.save(folder / "compare_contact_sheet.png")
