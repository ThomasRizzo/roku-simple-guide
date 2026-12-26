#!/usr/bin/env python3
"""Generate Roku channel poster and splash PNG assets under images/.

Uses Pillow when available for crisp typography, with a zero-dependency
pure-stdlib PNG fallback so packaging works on any Python 3 environment.
"""

from __future__ import annotations

import os
import struct
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
IMAGES_DIR = ROOT / "images"

ASSETS = [
    ("channel-poster_hd.png", 290, 218, "poster"),
    ("channel-poster_fhd.png", 540, 405, "poster"),
    ("splash_hd.png", 1280, 720, "splash"),
    ("splash_fhd.png", 1920, 1080, "splash"),
]

BG = (11, 18, 32)       # #0b1220
CARD = (22, 34, 56)     # #162238
ACCENT = (250, 204, 21) # #facc15
WHITE = (248, 250, 252) # #f8fafc
MUTED = (203, 213, 225) # #cbd5e1


def _write_png_stdlib(path: Path, width: int, height: int, kind: str) -> None:
    """Pure-stdlib RGB PNG writer drawing a crisp high-contrast card."""
    border = max(4, min(width, height) // 40)
    margin_x = width // 10
    margin_y = height // 8
    bar_h = max(8, height // 16)

    rows = bytearray()
    for y in range(height):
        rows.append(0)  # filter type 0 (None)
        in_card_y = margin_y <= y < height - margin_y
        in_border_y = (
            in_card_y
            and (y < margin_y + border or y >= height - margin_y - border)
        )
        in_accent_bar = (
            (margin_y + border + bar_h) <= y < (margin_y + border + bar_h * 2)
        )
        for x in range(width):
            in_card_x = margin_x <= x < width - margin_x
            if in_card_x and in_card_y:
                in_border_x = (
                    x < margin_x + border or x >= width - margin_x - border
                )
                if in_border_x or in_border_y:
                    r, g, b = ACCENT
                elif in_accent_bar and (margin_x + border * 3) <= x < (width - margin_x - border * 3):
                    r, g, b = ACCENT if kind == "poster" else WHITE
                else:
                    r, g, b = CARD
            else:
                r, g, b = BG
            rows.extend((r, g, b))

    def chunk(tag: bytes, data: bytes) -> bytes:
        return (
            struct.pack("!I", len(data))
            + tag
            + data
            + struct.pack("!I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        )

    ihdr = struct.pack("!IIBBBBB", width, height, 8, 2, 0, 0, 0)
    idat = zlib.compress(bytes(rows), level=6)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")
    path.write_bytes(png)


def _load_font(size: int):
    from PIL import ImageFont

    candidates = [
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
        "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
    ]
    for candidate in candidates:
        if os.path.exists(candidate):
            return ImageFont.truetype(candidate, size=size)
    return ImageFont.load_default()


def _write_png_pillow(path: Path, width: int, height: int, kind: str) -> None:
    from PIL import Image, ImageDraw

    img = Image.new("RGB", (width, height), BG)
    draw = ImageDraw.Draw(img)

    pad_x = max(14, width // 14)
    pad_y = max(14, height // 12)
    border = max(4, min(width, height) // 48)
    radius = max(10, min(width, height) // 22)

    draw.rounded_rectangle(
        [pad_x, pad_y, width - pad_x, height - pad_y],
        radius=radius,
        fill=CARD,
        outline=ACCENT,
        width=border,
    )

    if kind == "poster":
        badge_w = int(width * 0.34)
        badge_h = int(height * 0.28)
        bx0 = (width - badge_w) // 2
        by0 = int(height * 0.20)
        draw.rounded_rectangle(
            [bx0, by0, bx0 + badge_w, by0 + badge_h],
            radius=max(6, radius // 2),
            fill=ACCENT,
        )
        font_badge = _load_font(max(18, int(height * 0.16)))
        font_title = _load_font(max(16, int(height * 0.13)))
        draw.text((width // 2, by0 + badge_h // 2), "TV", fill=BG, font=font_badge, anchor="mm")
        draw.text((width // 2, int(height * 0.64)), "SIMPLE", fill=WHITE, font=font_title, anchor="mm")
        draw.text((width // 2, int(height * 0.79)), "GUIDE", fill=ACCENT, font=font_title, anchor="mm")
    else:
        badge_w = int(width * 0.16)
        badge_h = int(height * 0.16)
        bx0 = (width - badge_w) // 2
        by0 = int(height * 0.22)
        draw.rounded_rectangle(
            [bx0, by0, bx0 + badge_w, by0 + badge_h],
            radius=max(12, radius // 2),
            fill=ACCENT,
        )
        font_badge = _load_font(max(36, int(height * 0.085)))
        font_title = _load_font(max(44, int(height * 0.095)))
        font_sub = _load_font(max(24, int(height * 0.042)))
        draw.text((width // 2, by0 + badge_h // 2), "TV", fill=BG, font=font_badge, anchor="mm")
        draw.text((width // 2, int(height * 0.53)), "Simple TV Guide", fill=WHITE, font=font_title, anchor="mm")
        draw.text((width // 2, int(height * 0.68)), "Loading your channels...", fill=MUTED, font=font_sub, anchor="mm")

    img.save(path, format="PNG", optimize=True)


def main() -> None:
    IMAGES_DIR.mkdir(parents=True, exist_ok=True)
    try:
        import PIL  # noqa: F401
        writer = _write_png_pillow
        mode = "Pillow"
    except ImportError:
        writer = _write_png_stdlib
        mode = "stdlib"

    for filename, width, height, kind in ASSETS:
        out_path = IMAGES_DIR / filename
        writer(out_path, width, height, kind)
        print(f"Generated {out_path.relative_to(ROOT)} ({width}x{height}, {mode})")


if __name__ == "__main__":
    main()
