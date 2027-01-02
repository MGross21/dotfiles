import re
import sys
from pathlib import Path

root, base, outline = Path(sys.argv[1]), sys.argv[2], sys.argv[3]

# Drawn in plain black and white instead of the placeholder colors.
HANDS = {"hand1", "hand2", "move"}
# Gradient stops of the two spinners, as shares of the outline color.
SPINNER = {
    "#52CF30": 0.15, "#3BBD1C": 0.15,
    "#14ADF6": 0.32, "#1191F4": 0.32,
    "#CA70E1": 0.49, "#B452CB": 0.49,
    "#FF645D": 0.66, "#FF4332": 0.66,
    "#FBB114": 0.83, "#FF9508": 0.83,
    "#FFD305": 1.0, "#FDCF01": 1.0,
    "#75DDFB": 1.0, "#37B4F6": 0.7,
    "#50B3ED": 0.5, "#2960D9": 0.2,
}  # fmt: skip


def channels(color: str) -> list[int]:
    return [int(color[i : i + 2], 16) for i in (1, 3, 5)]


def mix(share: float) -> str:
    pairs = zip(channels(base), channels(outline))
    return "#" + "".join(f"{round(b + (o - b) * share):02x}" for b, o in pairs)


colors = {"#00FF00": base, "#0000FF": outline}
spinner = {color: mix(share) for color, share in SPINNER.items()}

for svg in root.rglob("*.svg"):
    table = dict(colors)
    if svg.parent != root:
        table |= spinner
    text = re.sub(
        r"#[0-9A-Fa-f]{6}\b",
        lambda m: table.get(m[0].upper(), m[0]),
        svg.read_text(),
    )
    if svg.stem in HANDS:
        text = text.replace('fill="white"', f'fill="{base}"')
        text = text.replace('stroke="black"', f'stroke="{outline}"')
    svg.write_text(text)
