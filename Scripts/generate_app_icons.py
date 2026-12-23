#!/usr/bin/env python3
"""Generate the four JetBatu app icon sets with only the Python standard library.

No Pillow, no cairosvg, no external assets: shapes are rasterised with an even-odd scanline filler into an
RGBA byte buffer, box-downsampled for anti-aliasing, and encoded as PNG using `zlib` + `struct` + `binascii`.

    python3 Scripts/generate_app_icons.py
    python3 Scripts/generate_app_icons.py --self-test
"""

from __future__ import annotations

import argparse
import json
import math
import shutil
import struct
import sys
import zlib
from pathlib import Path
from typing import Iterable, Sequence

REPO_ROOT = Path(__file__).resolve().parent.parent
CATALOG = REPO_ROOT / "App/Assets.xcassets"
IOS_SET = CATALOG / "AppIcon.appiconset"
MAC_SET = CATALOG / "AppIcon-macOS.appiconset"
ALT_DIR = REPO_ROOT / "App/Resources/AltIcons"
WATCH_SET = REPO_ROOT / "Watch/Assets.xcassets/AppIcon.appiconset"

Color = tuple[int, int, int, int]
Point = tuple[float, float]
Polygon = Sequence[Point]

IOS_MATRIX: tuple[tuple[str, str, str, int], ...] = (
    ("iphone", "20x20", "2x", 40),
    ("iphone", "20x20", "3x", 60),
    ("iphone", "29x29", "2x", 58),
    ("iphone", "29x29", "3x", 87),
    ("iphone", "40x40", "2x", 80),
    ("iphone", "40x40", "3x", 120),
    ("iphone", "60x60", "2x", 120),
    ("iphone", "60x60", "3x", 180),
    ("ipad", "20x20", "1x", 20),
    ("ipad", "20x20", "2x", 40),
    ("ipad", "29x29", "1x", 29),
    ("ipad", "29x29", "2x", 58),
    ("ipad", "40x40", "1x", 40),
    ("ipad", "40x40", "2x", 80),
    ("ipad", "76x76", "1x", 76),
    ("ipad", "76x76", "2x", 152),
    ("ipad", "83.5x83.5", "2x", 167),
    ("ios-marketing", "1024x1024", "1x", 1024),
)

MAC_MATRIX: tuple[tuple[str, str, int], ...] = (
    ("16x16", "1x", 16),
    ("16x16", "2x", 32),
    ("32x32", "1x", 32),
    ("32x32", "2x", 64),
    ("128x128", "1x", 128),
    ("128x128", "2x", 256),
    ("256x256", "1x", 256),
    ("256x256", "2x", 512),
    ("512x512", "1x", 512),
    ("512x512", "2x", 1024),
)

ALT_SIZES: tuple[int, ...] = (120, 152, 180, 1024)

VARIANTS: dict[str, dict[str, object]] = {
    "TerminalPaper": {
        "slug": "terminalPaper",
        "background": (244, 239, 230, 255),
        "primary": (20, 33, 61, 255),
        "accent": (198, 158, 96, 255),
        "style": "paper",
    },
    "OLEDCockpit": {
        "slug": "oledCockpit",
        "background": (5, 6, 10, 255),
        "primary": (232, 241, 255, 255),
        "accent": (242, 169, 59, 255),
        "style": "oled",
    },
    "RadarEmerald": {
        "slug": "radarEmerald",
        "background": (4, 17, 12, 255),
        "primary": (34, 229, 138, 255),
        "accent": (12, 92, 58, 255),
        "style": "radar",
    },
    "ConcordeSlate": {
        "slug": "concordeSlate",
        "background": (44, 52, 64, 255),
        "primary": (201, 214, 232, 255),
        "accent": (112, 199, 214, 255),
        "style": "slate",
    },
}


def rect(x0: float, y0: float, x1: float, y1: float) -> list[Point]:
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


def disc(cx: float, cy: float, radius: float, steps: int = 128) -> list[Point]:
    points: list[Point] = []
    for step in range(steps):
        angle = 2.0 * math.pi * step / steps
        points.append((cx + radius * math.cos(angle), cy + radius * math.sin(angle)))
    return points


def ring(cx: float, cy: float, outer: float, inner: float, steps: int = 128) -> list[Point]:
    points = disc(cx, cy, outer, steps)
    points.extend(reversed(disc(cx, cy, inner, steps)))
    return points


def wedge(cx: float, cy: float, radius: float, start: float, end: float, steps: int = 48) -> list[Point]:
    points: list[Point] = [(cx, cy)]
    for step in range(steps + 1):
        angle = math.radians(start + (end - start) * step / steps)
        points.append((cx + radius * math.cos(angle), cy + radius * math.sin(angle)))
    return points


def emblem() -> list[Polygon]:
    return [
        [(0.500, 0.055), (0.545, 0.330), (0.545, 0.815), (0.500, 0.945), (0.455, 0.815), (0.455, 0.330)],
        [(0.472, 0.350), (0.055, 0.630), (0.070, 0.690), (0.472, 0.530)],
        [(0.528, 0.350), (0.945, 0.630), (0.930, 0.690), (0.528, 0.530)],
        [(0.472, 0.760), (0.215, 0.905), (0.235, 0.945), (0.472, 0.845)],
        [(0.528, 0.760), (0.785, 0.905), (0.765, 0.945), (0.528, 0.845)],
    ]


def translucent(color: Color, alpha: int) -> Color:
    return (color[0], color[1], color[2], alpha)


def variant_shapes(variant: dict[str, object]) -> list[tuple[Polygon, Color]]:
    background = variant["background"]
    primary = variant["primary"]
    accent = variant["accent"]
    style = variant["style"]
    assert isinstance(background, tuple) and isinstance(primary, tuple) and isinstance(accent, tuple)

    shapes: list[tuple[Polygon, Color]] = [(rect(0.0, 0.0, 1.0, 1.0), background)]

    if style == "paper":
        shapes.append((ring(0.5, 0.5, 0.905, 0.887), translucent(accent, 170)))
        shapes.append((ring(0.5, 0.5, 0.705, 0.694), translucent(accent, 120)))
        shapes.append((rect(0.0, 0.715, 1.0, 0.726), translucent(accent, 90)))
    elif style == "oled":
        shapes.append((ring(0.5, 0.5, 0.895, 0.876), translucent(primary, 60)))
        shapes.append((wedge(0.5, 0.5, 0.700, 200.0, 258.0), translucent(accent, 150)))
        shapes.append((rect(0.0, 0.718, 1.0, 0.729), translucent(primary, 55)))
    elif style == "radar":
        for radius in (0.905, 0.760, 0.615, 0.470):
            shapes.append((ring(0.5, 0.5, radius, radius - 0.010), translucent(primary, 70)))
        shapes.append((wedge(0.5, 0.5, 0.905, 20.0, 62.0), translucent(primary, 90)))
        shapes.append((rect(0.5 - 0.004, 0.075, 0.5 + 0.004, 0.925), translucent(primary, 45)))
        shapes.append((rect(0.075, 0.5 - 0.004, 0.925, 0.5 + 0.004), translucent(primary, 45)))
    elif style == "slate":
        shapes.append(([(0.0, 0.92), (0.78, 0.0), (1.0, 0.0), (0.22, 0.92)], translucent(accent, 55)))
        shapes.append(([(0.0, 0.52), (0.42, 0.0), (0.56, 0.0), (0.14, 0.52)], translucent(accent, 35)))
        shapes.append((ring(0.5, 0.5, 0.912, 0.898), translucent(primary, 70)))

    for polygon in emblem():
        shapes.append((polygon, primary))
    return shapes


def blank_canvas(size: int) -> bytearray:
    return bytearray(size * size * 4)


def fill_polygon(canvas: bytearray, size: int, polygon: Polygon, color: Color) -> None:
    count = len(polygon)
    if count < 3:
        return
    alpha = color[3]
    if alpha == 0:
        return
    ys = [point[1] * size for point in polygon]
    y_start = max(0, int(math.floor(min(ys))))
    y_end = min(size - 1, int(math.ceil(max(ys))))
    stride = size * 4
    opaque = alpha == 255

    for row in range(y_start, y_end + 1):
        center = row + 0.5
        crossings: list[float] = []
        for index in range(count):
            x0, y0 = polygon[index]
            x1, y1 = polygon[(index + 1) % count]
            ay = y0 * size
            by = y1 * size
            if ay == by:
                continue
            if (ay <= center < by) or (by <= center < ay):
                ratio = (center - ay) / (by - ay)
                crossings.append((x0 + ratio * (x1 - x0)) * size)
        if len(crossings) < 2:
            continue
        crossings.sort()
        for index in range(0, len(crossings) - 1, 2):
            left = max(0, int(round(crossings[index])))
            right = min(size, int(round(crossings[index + 1])))
            if right <= left:
                continue
            if opaque:
                start = row * stride + left * 4
                canvas[start:start + (right - left) * 4] = bytes(color) * (right - left)
            else:
                source = bytes(color[:3])
                for column in range(left, right):
                    offset = row * stride + column * 4
                    for channel in range(3):
                        destination = canvas[offset + channel]
                        canvas[offset + channel] = (
                            source[channel] * alpha + destination * (255 - alpha)
                        ) // 255
                    canvas[offset + 3] = 255


def downsample(source: bytearray, big: int, target: int, factor: int) -> bytearray:
    output = bytearray(target * target * 4)
    total = factor * factor
    source_stride = big * 4
    target_stride = target * 4
    for row in range(target):
        base_offsets = [(row * factor + step) * source_stride for step in range(factor)]
        for column in range(target):
            red = green = blue = alpha = 0
            for base in base_offsets:
                offset = base + column * factor * 4
                for step in range(factor):
                    index = offset + step * 4
                    red += source[index]
                    green += source[index + 1]
                    blue += source[index + 2]
                    alpha += source[index + 3]
            out = row * target_stride + column * 4
            output[out] = red // total
            output[out + 1] = green // total
            output[out + 2] = blue // total
            output[out + 3] = alpha // total
    return output


def render(size: int, variant: dict[str, object]) -> bytearray:
    factor = 2 if size >= 512 else 3
    if size <= 40:
        factor = 4
    big = size * factor
    canvas = blank_canvas(big)
    for polygon, color in variant_shapes(variant):
        fill_polygon(canvas, big, polygon, color)
    return downsample(canvas, big, size, factor)


def png_bytes(blob: bytearray, size: int) -> bytes:
    stride = size * 4
    raw = bytearray()
    for row in range(size):
        raw.append(0)
        raw += blob[row * stride:(row + 1) * stride]

    def chunk(tag: bytes, payload: bytes) -> bytes:
        return (
            struct.pack(">I", len(payload))
            + tag
            + payload
            + struct.pack(">I", zlib.crc32(tag + payload) & 0xFFFFFFFF)
        )

    header = struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)
    return (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", header)
        + chunk(b"IDAT", zlib.compress(bytes(raw), 9))
        + chunk(b"IEND", b"")
    )


def validate_png(payload: bytes, expected_size: int | None = None) -> list[str]:
    errors: list[str] = []
    if not payload.startswith(b"\x89PNG\r\n\x1a\n"):
        return ["missing PNG signature"]
    offset = 8
    seen_iend = False
    seen_ihdr = False
    idat = bytearray()
    width = height = 0
    while offset + 8 <= len(payload):
        length = struct.unpack(">I", payload[offset:offset + 4])[0]
        tag = payload[offset + 4:offset + 8]
        body = payload[offset + 8:offset + 8 + length]
        if len(body) != length:
            errors.append(f"truncated {tag!r} chunk")
            break
        crc = payload[offset + 8 + length:offset + 12 + length]
        if len(crc) != 4:
            errors.append(f"missing CRC for {tag!r}")
            break
        if struct.unpack(">I", crc)[0] != (zlib.crc32(tag + body) & 0xFFFFFFFF):
            errors.append(f"bad CRC for {tag!r}")
        if tag == b"IHDR":
            seen_ihdr = True
            width, height, depth, color_type = struct.unpack(">IIBB", body[:10])
            if depth != 8 or color_type != 6:
                errors.append(f"unexpected bit depth/colour type {depth}/{color_type}")
            if width != height:
                errors.append(f"icon is not square: {width}x{height}")
        elif tag == b"IDAT":
            idat += body
        elif tag == b"IEND":
            seen_iend = True
        offset += 12 + length
    if not seen_ihdr:
        errors.append("no IHDR chunk")
    if not seen_iend:
        errors.append("no IEND chunk")
    if expected_size is not None and (width, height) != (expected_size, expected_size):
        errors.append(f"expected {expected_size}x{expected_size}, found {width}x{height}")
    if idat:
        try:
            raw = zlib.decompress(bytes(idat))
        except zlib.error as error:
            errors.append(f"IDAT does not inflate: {error}")
        else:
            if height and len(raw) != height * (1 + width * 4):
                errors.append("inflated scanline length does not match the declared size")
    return errors


def write(path: Path, payload: bytes) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(payload)


def alternate_set_dir(name: str) -> Path:
    return CATALOG / f"AppIcon-{name}.appiconset"


def contents_ios() -> dict[str, object]:
    images: list[dict[str, str]] = []
    for idiom, size, scale, pixels in IOS_MATRIX:
        images.append({"filename": f"icon-{pixels}.png", "idiom": idiom, "scale": scale, "size": size})
    return {"images": images, "info": {"author": "xcode", "version": 1}}


def prune_pngs(directory: Path, keep: set[str]) -> int:
    if not directory.exists():
        return 0
    removed = 0
    for path in sorted(directory.glob("*.png")):
        if path.name not in keep:
            path.unlink()
            removed += 1
    return removed


def mac_file_name(size: str, scale: str) -> str:
    return f"icon-mac-{size}-{scale}.png"


def contents_watch() -> dict[str, object]:
    return {
        "images": [
            {
                "filename": "icon-1024.png",
                "idiom": "universal",
                "platform": "watchos",
                "size": "1024x1024",
            }
        ],
        "info": {"author": "xcode", "version": 1},
    }


def contents_macos() -> dict[str, object]:
    images: list[dict[str, str]] = []
    for size, scale, _pixels in MAC_MATRIX:
        images.append(
            {"filename": mac_file_name(size, scale), "idiom": "mac", "scale": scale, "size": size}
        )
    return {"images": images, "info": {"author": "xcode", "version": 1}}


def build(_root: Path, output_root: Path) -> dict[str, int]:
    render_cache: dict[tuple[str, int], bytes] = {}

    def icon(name: str, size: int) -> bytes:
        key = (name, size)
        if key not in render_cache:
            render_cache[key] = png_bytes(render(size, VARIANTS[name]), size)
        return render_cache[key]

    written = 0
    pruned = 0
    ios_dir = output_root / IOS_SET.relative_to(REPO_ROOT)
    mac_dir = output_root / MAC_SET.relative_to(REPO_ROOT)
    alt_dir = output_root / ALT_DIR.relative_to(REPO_ROOT)
    watch_dir = output_root / WATCH_SET.relative_to(REPO_ROOT)

    primary_name = "TerminalPaper"
    ios_names = {f"icon-{pixels}.png" for _idiom, _size, _scale, pixels in IOS_MATRIX}
    for name in sorted(ios_names):
        write(ios_dir / name, icon(primary_name, int(name.removeprefix("icon-").removesuffix(".png"))))
        written += 1
    write(ios_dir / "Contents.json", json.dumps(contents_ios(), indent=2).encode() + b"\n")
    written += 1
    pruned += prune_pngs(ios_dir, ios_names)

    mac_names: set[str] = set()
    for size, scale, pixels in MAC_MATRIX:
        name = mac_file_name(size, scale)
        mac_names.add(name)
        write(mac_dir / name, icon(primary_name, pixels))
        written += 1
    write(mac_dir / "Contents.json", json.dumps(contents_macos(), indent=2).encode() + b"\n")
    written += 1
    pruned += prune_pngs(mac_dir, mac_names)

    write(watch_dir / "icon-1024.png", icon(primary_name, 1024))
    written += 1
    write(watch_dir / "Contents.json", json.dumps(contents_watch(), indent=2).encode() + b"\n")
    written += 1

    alt_names: set[str] = set()
    for name in VARIANTS:
        for pixels in ALT_SIZES:
            file_name = f"AppIcon-{name}-{pixels}.png"
            alt_names.add(file_name)
            write(alt_dir / file_name, icon(name, pixels))
            written += 1
    pruned += prune_pngs(alt_dir, alt_names)

    for name in VARIANTS:
        if name == primary_name:
            continue
        alternate_set = alternate_set_dir(name)
        for _idiom, _size, _scale, pixels in IOS_MATRIX:
            write(alternate_set / f"icon-{pixels}.png", icon(name, pixels))
            written += 1
        write(alternate_set / "Contents.json", json.dumps(contents_ios(), indent=2).encode() + b"\n")
        written += 1
        pruned += prune_pngs(alternate_set, ios_names)

    return {"written": written, "pruned": pruned}


def self_test() -> int:
    failures: list[str] = []
    tmp = REPO_ROOT / "Scripts/.iconselftest"
    if tmp.exists():
        shutil.rmtree(tmp)
    tmp.mkdir(parents=True)

    def check(condition: bool, label: str) -> None:
        if not condition:
            failures.append(label)

    sample = png_bytes(render(64, VARIANTS["ConcordeSlate"]), 64)
    check(validate_png(sample, 64) == [], f"generated icon must validate: {validate_png(sample, 64)}")
    check(validate_png(sample, 32) != [], "wrong expected size must fail")

    truncated = sample[:-20]
    check(validate_png(truncated) != [], "truncated PNG must fail")

    corrupted = bytearray(sample)
    corrupted[30] ^= 0xFF
    check(validate_png(bytes(corrupted)) != [], "corrupted chunk must fail CRC")

    wrong_signature = b"XXXX" + sample[4:]
    check(validate_png(wrong_signature) != [], "bad signature must fail")

    check(sample == png_bytes(render(64, VARIANTS["ConcordeSlate"]), 64), "rendering must be deterministic")

    distinct = {name: png_bytes(render(64, VARIANTS[name]), 64) for name in VARIANTS}
    check(len(set(distinct.values())) == len(VARIANTS), "each variant must produce a distinct icon")

    for name, payload in distinct.items():
        write(tmp / f"{name}.png", payload)
        check(validate_png(payload, 64) == [], f"{name} icon must validate")

    index = contents_ios()
    filenames = {entry["filename"] for entry in index["images"]}
    for pixels in {entry[3] for entry in IOS_MATRIX}:
        check(f"icon-{pixels}.png" in filenames, f"iOS Contents.json must reference icon-{pixels}.png")
    check(len(filenames) == len({entry[3] for entry in IOS_MATRIX}), "iOS filenames must be deduplicated by size")
    check(all(entry["idiom"] for entry in index["images"]), "every iOS entry needs an idiom")
    check(contents_macos()["images"][0]["idiom"] == "mac", "macOS entries use the mac idiom")
    watch_index = contents_watch()
    check(watch_index["images"][0]["platform"] == "watchos", "watch entries declare the watchos platform")
    check(
        watch_index["images"][0]["filename"] == "icon-1024.png",
        "watch entries point at the 1024 marketing icon",
    )

    shutil.rmtree(tmp)

    if failures:
        print(f"generate_app_icons.py --self-test: FAIL ({len(failures)} assertions)")
        for failure in failures:
            print(f"  - {failure}")
        return 1
    print("generate_app_icons.py --self-test: PASS")
    return 0


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description="Generate JetBatu icon sets with the standard library")
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument("--output", type=Path, default=REPO_ROOT, help=argparse.SUPPRESS)
    args = parser.parse_args(argv)

    if args.self_test:
        return self_test()

    info = build(REPO_ROOT, args.output)
    print(
        f"generate_app_icons.py: wrote {info['written']} files across {len(VARIANTS)} icon variants"
        f" (pruned {info['pruned']} stale)"
    )
    print(f"  iOS/iPadOS : {IOS_SET.relative_to(REPO_ROOT)}")
    print(f"  macOS      : {MAC_SET.relative_to(REPO_ROOT)}")
    print(f"  alternates : {ALT_DIR.relative_to(REPO_ROOT)}")
    for name in VARIANTS:
        if name == "TerminalPaper":
            continue
        print(f"  icon set   : {alternate_set_dir(name).relative_to(REPO_ROOT)}")
    print(f"  watch      : {WATCH_SET.relative_to(REPO_ROOT)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
