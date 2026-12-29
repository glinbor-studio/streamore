#!/usr/bin/env python3
"""Generate the Microsoft Store logos from the app icon.

Requires Pillow:

    python3 tool/generate_store_art.py

Writes docs/screenshots/store/art/.
"""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "docs/screenshots/store/art"
FONT = ROOT / "assets/fonts/Archivo-ExtraBold.ttf"

# Same colors as the app icon and AppColors.
LIGHT = (58, 58, 66)
BACKGROUND = (10, 10, 11)
TEXT = (247, 247, 248)


def background(size):
    """The diagonal gradient of the icon, at any size."""
    # Drawn small and enlarged: a gradient has no detail to lose.
    small = Image.new("RGB", (128, 128))
    for x in range(128):
        for y in range(128):
            t = (x + y) / 254
            small.putpixel(
                (x, y),
                tuple(round(a + (b - a) * t) for a, b in zip(LIGHT, BACKGROUND)),
            )
    return small.resize(size, Image.Resampling.BICUBIC)


def logo(height):
    """The play triangle alone, cut to its edges."""
    image = Image.open(ROOT / "assets/brand/icon-foreground-1024.png").convert("RGBA")
    image = image.crop(image.getbbox())
    width = round(image.width * height / image.height)
    return image.resize((width, height), Image.Resampling.LANCZOS)


def art(size, logo_height, name_size=0):
    """The logo centred, with the name of the app below."""
    image = background(size)
    mark = logo(logo_height)
    gap = name_size // 2
    top = (size[1] - logo_height - gap - name_size) // 2
    image.paste(mark, ((size[0] - mark.width) // 2, top), mark)
    if name_size:
        ImageDraw.Draw(image).text(
            (size[0] // 2, top + logo_height + gap),
            "Streamore",
            font=ImageFont.truetype(FONT, name_size),
            fill=TEXT,
            anchor="mt",
        )
    return image


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    images = {
        "poster-9x16.png": art((1440, 2160), 620, 200),
        "box-1x1.png": art((2160, 2160), 820, 260),
        # Partner Center asks for no text here.
        "hero-16x9.png": art((1920, 1080), 520),
    }
    icon = Image.open(ROOT / "assets/brand/icon-1024.png").convert("RGBA")
    for side in (300, 150, 71):
        images[f"icon-{side}.png"] = icon.resize(
            (side, side), Image.Resampling.LANCZOS
        )
    for name, image in images.items():
        image.save(OUT / name, optimize=True)
        print(f"{name} {image.width}x{image.height}")


if __name__ == "__main__":
    main()
