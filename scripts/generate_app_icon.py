#!/usr/bin/env python3
"""Generate the 1024pt Kumo app icon. Run from the project root."""

from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter


ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png"
SIZE = 2048
SCALE = SIZE / 1024


def cubic(p0, p1, p2, p3, steps=70):
    points = []
    for i in range(steps + 1):
        t = i / steps
        mt = 1 - t
        x = mt**3 * p0[0] + 3 * mt**2 * t * p1[0] + 3 * mt * t**2 * p2[0] + t**3 * p3[0]
        y = mt**3 * p0[1] + 3 * mt**2 * t * p1[1] + 3 * mt * t**2 * p2[1] + t**3 * p3[1]
        points.append((x * SIZE, y * SIZE))
    return points


def path(segments):
    pts = []
    for segment in segments:
        p = cubic(*segment)
        if pts:
            pts.extend(p[1:])
        else:
            pts.extend(p)
    return pts


def linear_field(top, bottom, horizontal=False):
    """RGBA gradient as numpy array."""
    y = np.linspace(0, 1, SIZE)[:, None]
    x = np.linspace(0, 1, SIZE)[None, :]
    if horizontal:
        t = np.broadcast_to(x, (SIZE, SIZE))
    else:
        t = np.broadcast_to(y, (SIZE, SIZE))
    top = np.array(top, dtype=np.float32)
    bottom = np.array(bottom, dtype=np.float32)
    return top[None, None, :] * (1 - t[..., None]) + bottom[None, None, :] * t[..., None]


def main():
    OUT.parent.mkdir(parents=True, exist_ok=True)
    shutil_style_assets = OUT.parent.parent
    (shutil_style_assets / "Contents.json").write_text(
        '{\n  "info" : {\n    "author" : "xcode",\n    "version" : 1\n  }\n}\n'
    )
    (OUT.parent / "Contents.json").write_text(
        '{\n'
        '  "images" : [\n'
        '    {\n'
        '      "filename" : "AppIcon-1024.png",\n'
        '      "idiom" : "universal",\n'
        '      "platform" : "ios",\n'
        '      "size" : "1024x1024"\n'
        '    }\n'
        '  ],\n'
        '  "info" : {\n'
        '    "author" : "xcode",\n'
        '    "version" : 1\n'
        '  }\n'
        '}\n'
    )

    # Deep ink-green gradient with a diagonal lime light source.
    yy, xx = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32) / SIZE

    def radial(cx, cy, radius, color, strength):
        dist = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2) / radius
        alpha = np.clip(1 - dist, 0, 1) ** 2 * strength
        return alpha[..., None] * np.array(color, dtype=np.float32)[None, None, :]

    bg = linear_field((12 / 255, 20 / 255, 17 / 255, 1), (5 / 255, 9 / 255, 8 / 255, 1))
    bg[..., :3] += radial(0.24, 0.16, 0.72, (0.55, 0.92, 0.25), 0.17)
    bg[..., :3] += radial(0.82, 0.86, 0.68, (0.28, 0.85, 0.75), 0.13)
    background = Image.fromarray(np.uint8(np.clip(bg[..., :3], 0, 1) * 255), mode="RGB").convert("RGBA")

    # Very quiet orbit lines give the icon a technical, instrument-like feel.
    line_layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(line_layer)
    for radius, opacity in ((0.46, 18), (0.61, 11), (0.76, 7)):
        r = radius * SIZE
        box = (SIZE * 0.54 - r, SIZE * 0.45 - r, SIZE * 0.54 + r, SIZE * 0.45 + r)
        draw.ellipse(box, outline=(255, 255, 255, opacity), width=max(2, int(2.5 * SCALE)))
    background = Image.alpha_composite(background, line_layer)

    # The Kumo glyph: three wind streams that curl at their ends.
    strokes = [
        path([
            ((0.215, 0.355), (0.37, 0.355), (0.51, 0.355), (0.615, 0.355)),
            ((0.615, 0.355), (0.705, 0.355), (0.752, 0.305), (0.752, 0.235)),
            ((0.752, 0.235), (0.752, 0.165), (0.675, 0.128), (0.607, 0.162)),
            ((0.607, 0.162), (0.555, 0.188), (0.562, 0.248), (0.618, 0.264)),
        ]),
        path([
            ((0.150, 0.500), (0.35, 0.500), (0.60, 0.500), (0.785, 0.500)),
            ((0.785, 0.500), (0.882, 0.500), (0.906, 0.565), (0.878, 0.624)),
            ((0.878, 0.624), (0.850, 0.680), (0.778, 0.667), (0.759, 0.610)),
            ((0.759, 0.610), (0.748, 0.572), (0.772, 0.542), (0.814, 0.542)),
        ]),
        path([
            ((0.268, 0.650), (0.39, 0.650), (0.47, 0.650), (0.548, 0.650)),
            ((0.548, 0.650), (0.633, 0.650), (0.660, 0.710), (0.624, 0.755)),
            ((0.624, 0.755), (0.590, 0.795), (0.530, 0.777), (0.524, 0.735)),
        ]),
    ]
    width = int(0.066 * SIZE)

    glyph_mask = Image.new("L", (SIZE, SIZE), 0)
    mask_draw = ImageDraw.Draw(glyph_mask)
    radius = width / 2
    for pts in strokes:
        # A dense union of circles avoids Pillow's polyline-joint artefacts and gives
        # the rounded caps a clean, uniformly thick wind stroke.
        for p in pts:
            mask_draw.ellipse((p[0] - radius, p[1] - radius, p[0] + radius, p[1] + radius), fill=255)

    # Soft glow behind strokes.
    glow = glyph_mask.filter(ImageFilter.GaussianBlur(0.035 * SIZE))
    glow_rgba = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    glow_rgba.putalpha(glow.point(lambda v: int(v * 0.52)))
    glow_color = Image.new("RGBA", (SIZE, SIZE), (170, 255, 103, 255))
    glow_color.putalpha(glow_rgba.getchannel("A"))
    background = Image.alpha_composite(background, glow_color)

    # Gradient fill for the glyph.
    grad = linear_field((0.86, 1.0, 0.42, 1), (0.38, 0.95, 0.76, 1), horizontal=True)
    glyph = Image.fromarray(np.uint8(np.clip(grad[..., :3], 0, 1) * 255), mode="RGB").convert("RGBA")
    glyph.putalpha(glyph_mask)
    background = Image.alpha_composite(background, glyph)

    icon = background.convert("RGB").resize((1024, 1024), Image.Resampling.LANCZOS)
    icon.save(OUT, format="PNG")
    print(f"wrote {OUT}")


if __name__ == "__main__":
    main()
