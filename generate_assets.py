#!/usr/bin/env python3
"""Build CranKlown's marketing and Playdate image set.

The original, text-free illustrations live in ``../art/source``.  This script
adds the exact wordmark, writes the itch.io exports beside the project, and
derives the complete Playdate launcher image set under ``source/images``.

Run from any directory with::

    python3 CranKlown/CranKlown/generate_assets.py
"""

from __future__ import annotations

import pathlib

from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageOps


PROJECT_ROOT = pathlib.Path(__file__).resolve().parent
MARKETING_ROOT = PROJECT_ROOT.parent
ART = MARKETING_ROOT / "art"
ART_SOURCE = ART / "source"
IMAGES = PROJECT_ROOT / "source" / "images"
HIGHLIGHT = IMAGES / "card-highlighted"

BANNER_ILLUSTRATION = ART_SOURCE / "CranKlown-banner-illustration.png"
COVER_ILLUSTRATION = ART_SOURCE / "CranKlown-cover-illustration.png"
BANNER_MASTER = MARKETING_ROOT / "CranKlown-banner.png"
COVER_MASTER = MARKETING_ROOT / "CranKlown-cover.png"

TITLE = "CranKlown"
BANNER_MASTER_SIZE = (3104, 1376)
COVER_MASTER_SIZE = (2306, 1824)
BANNER_WEB_SIZE = (1920, 850)
COVER_WEB_SIZE = (630, 500)
CARD_SIZE = (350, 155)
LAUNCH_SIZE = (400, 240)
ICON_SIZE = (32, 32)
HIGHLIGHT_FRAMES = 10
MAX_ZOOM = 0.04

FONT_CANDIDATES = (
    pathlib.Path("/System/Library/Fonts/Supplemental/Impact.ttf"),
    pathlib.Path("/System/Library/Fonts/Supplemental/DIN Condensed Bold.ttf"),
    pathlib.Path("/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed-Bold.ttf"),
)


def crop_to_ratio(image: Image.Image, ratio: float) -> Image.Image:
    """Return the largest centered crop with the requested aspect ratio."""
    width, height = image.size
    if width / height > ratio:
        crop_width = round(height * ratio)
        left = (width - crop_width) // 2
        return image.crop((left, 0, left + crop_width, height))
    crop_height = round(width / ratio)
    top = (height - crop_height) // 2
    return image.crop((0, top, width, top + crop_height))


def prepare(image: Image.Image) -> Image.Image:
    """Remove color casts while preserving the ink-and-paper texture."""
    return ImageOps.autocontrast(image.convert("L"), cutoff=1)


def resized(image: Image.Image, size: tuple[int, int]) -> Image.Image:
    return crop_to_ratio(prepare(image), size[0] / size[1]).resize(
        size, Image.Resampling.LANCZOS
    )


def display_font() -> pathlib.Path:
    for candidate in FONT_CANDIDATES:
        if candidate.exists():
            return candidate
    raise FileNotFoundError(
        "No condensed display font found; checked: "
        + ", ".join(str(path) for path in FONT_CANDIDATES)
    )


def wordmark(max_width: int, max_height: int) -> Image.Image:
    """Render the exact title as a compact, ink-heavy monochrome mask."""
    font_path = display_font()
    low, high = 12, max_height * 2
    best_font = ImageFont.truetype(str(font_path), low)
    while low <= high:
        size = (low + high) // 2
        face = ImageFont.truetype(str(font_path), size)
        left, top, right, bottom = face.getbbox(TITLE)
        if right - left <= max_width and bottom - top <= max_height:
            best_font = face
            low = size + 1
        else:
            high = size - 1

    left, top, right, bottom = best_font.getbbox(TITLE)
    padding = 12
    mask = Image.new(
        "L", (right - left + padding * 2, bottom - top + padding * 2), 0
    )
    draw = ImageDraw.Draw(mask)
    draw.text((padding - left, padding - top), TITLE, font=best_font, fill=255)
    return mask.filter(ImageFilter.MaxFilter(3))


def add_wordmark(
    image: Image.Image, *, top: int, max_width: int, max_height: int
) -> None:
    """Center a black title with a restrained paper-colored readability halo."""
    mask = wordmark(max_width, max_height)
    x = (image.width - mask.width) // 2
    halo = mask.filter(ImageFilter.MaxFilter(17))
    image.paste(255, (x, top), halo)
    image.paste(0, (x, top), mask)


def compose_masters() -> None:
    with Image.open(BANNER_ILLUSTRATION) as source:
        banner = resized(source, BANNER_MASTER_SIZE)
    add_wordmark(
        banner,
        top=30,
        max_width=int(BANNER_MASTER_SIZE[0] * 0.49),
        max_height=int(BANNER_MASTER_SIZE[1] * 0.18),
    )
    banner.save(BANNER_MASTER)

    with Image.open(COVER_ILLUSTRATION) as source:
        cover = resized(source, COVER_MASTER_SIZE)
    add_wordmark(
        cover,
        top=34,
        max_width=int(COVER_MASTER_SIZE[0] * 0.70),
        max_height=int(COVER_MASTER_SIZE[1] * 0.15),
    )
    cover.save(COVER_MASTER)


def make_icon() -> Image.Image:
    """Draw a crisp 1-bit clown mark that still reads at 32 pixels."""
    icon = Image.new("L", ICON_SIZE, 255)
    draw = ImageDraw.Draw(icon)

    # Pointed cap and pom-pom.
    draw.ellipse((14, 0, 18, 4), fill=0)
    draw.polygon(((16, 3), (8, 12), (24, 12)), fill=0)
    draw.line((11, 9, 21, 9), fill=255, width=1)

    # Ears, face, eyes, nose, and smile.
    draw.ellipse((5, 12, 10, 20), outline=0, width=2)
    draw.ellipse((22, 12, 27, 20), outline=0, width=2)
    draw.ellipse((8, 8, 24, 24), fill=255, outline=0, width=2)
    draw.ellipse((11, 13, 13, 15), fill=0)
    draw.ellipse((19, 13, 21, 15), fill=0)
    draw.ellipse((14, 15, 18, 19), fill=0)
    draw.arc((11, 14, 21, 22), start=25, end=155, fill=0, width=2)

    # Five-point collar and a tiny body make the silhouette unmistakable.
    draw.polygon(
        ((8, 22), (11, 21), (13, 25), (16, 22), (19, 25),
         (21, 21), (24, 22), (21, 28), (11, 28)),
        fill=0,
    )
    draw.rectangle((13, 27, 19, 31), fill=0)
    return icon


def make_launcher_assets(banner: Image.Image, cover: Image.Image) -> None:
    card_source = crop_to_ratio(prepare(banner), CARD_SIZE[0] / CARD_SIZE[1])
    card = card_source.resize(CARD_SIZE, Image.Resampling.LANCZOS)
    card.save(IMAGES / "card.png")
    ImageOps.invert(card).save(IMAGES / "card-pressed.png")

    width, height = card_source.size
    for frame in range(HIGHLIGHT_FRAMES):
        position = frame / (HIGHLIGHT_FRAMES - 1)
        pulse = 1 - abs(position * 2 - 1)
        trim = MAX_ZOOM * pulse
        box = (
            int(width * trim / 2),
            int(height * trim / 2),
            int(width * (1 - trim / 2)),
            int(height * (1 - trim / 2)),
        )
        card_source.crop(box).resize(
            CARD_SIZE, Image.Resampling.LANCZOS
        ).save(HIGHLIGHT / f"{frame + 1}.png")

    (HIGHLIGHT / "animation.txt").write_text(
        "loopCount = 0\nframes = "
        + ", ".join(str(index + 1) for index in range(HIGHLIGHT_FRAMES))
        + "\n",
        encoding="utf-8",
    )

    resized(banner, LAUNCH_SIZE).save(IMAGES / "launchImage.png")

    make_icon().save(IMAGES / "icon.png")


def save_jpeg(image: Image.Image, path: pathlib.Path, quality: int) -> None:
    image.convert("RGB").save(
        path, quality=quality, optimize=True, progressive=True
    )


def make_marketing_assets(banner: Image.Image, cover: Image.Image) -> None:
    card_preview = resized(banner, (CARD_SIZE[0] * 3, CARD_SIZE[1] * 3))
    card_preview.save(MARKETING_ROOT / "card_3x.png")
    resized(banner, (LAUNCH_SIZE[0] * 3, LAUNCH_SIZE[1] * 3)).save(
        MARKETING_ROOT / "launchImage_3x.png"
    )

    banner_web = resized(banner, BANNER_WEB_SIZE)
    save_jpeg(banner_web, MARKETING_ROOT / "CranKlown-banner.jpg", 94)
    save_jpeg(banner_web, MARKETING_ROOT / "banner.jpg", 94)

    cover_web = resized(cover, COVER_WEB_SIZE)
    cover_web.save(MARKETING_ROOT / "CranKlown-cover-630x500.png")
    save_jpeg(cover_web, MARKETING_ROOT / "CranKlown-cover.jpg", 90)
    save_jpeg(cover_web, MARKETING_ROOT / "cover.jpg", 90)


def main() -> None:
    ART.mkdir(parents=True, exist_ok=True)
    IMAGES.mkdir(parents=True, exist_ok=True)
    HIGHLIGHT.mkdir(parents=True, exist_ok=True)
    compose_masters()
    with Image.open(BANNER_MASTER) as banner, Image.open(COVER_MASTER) as cover:
        make_launcher_assets(banner, cover)
        make_marketing_assets(banner, cover)
    print(f"wrote marketing artwork to {MARKETING_ROOT}")
    print(f"wrote Playdate launcher artwork to {IMAGES}")


if __name__ == "__main__":
    main()
