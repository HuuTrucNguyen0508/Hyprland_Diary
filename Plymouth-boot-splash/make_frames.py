#!/usr/bin/env python3
"""Turn source/now-loading.mp4 into transparent, tightly cropped Plymouth frames.

The clip is drawn on a flat cream background. Pixels outside the outline are unmixed against that
colour (GIMP-style colour-to-alpha), so anti-aliased outlines keep their soft edge
on any background and video noise in the flat area becomes fully transparent.
"""
import pathlib
import subprocess
import sys

import numpy as np
from PIL import Image, ImageDraw

HERE = pathlib.Path(__file__).resolve().parent
SRC = HERE / "source" / "now-loading.mp4"
OUT = HERE / "theme"
BG = np.array([240, 228, 197], dtype=np.float32)  # sampled from the clip's corner
NOISE_LEVEL = 8  # max channel difference from BG that is still compression noise
EDGE_LEVEL = 90  # softer than this is the anti-aliased rim outside the outline
MARGIN = 8


def decode(path):
    probe = subprocess.run(
        ["ffprobe", "-v", "error", "-select_streams", "v:0",
         "-show_entries", "stream=width,height", "-of", "csv=p=0", str(path)],
        check=True, capture_output=True, text=True).stdout.strip()
    w, h = map(int, probe.split(","))
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", str(path), "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
        check=True, capture_output=True).stdout
    return np.frombuffer(raw, np.uint8).reshape(-1, h, w, 3).astype(np.float32)


def outside(dist):
    """Pixels connected to the frame border through near-background colour.

    Everything the dark outline encloses (grey hair, white face) is "inside" and
    stays opaque even where its colour is close to the background.
    """
    near = Image.fromarray(np.where(dist < EDGE_LEVEL, 255, 0).astype(np.uint8), "L")
    padded = Image.new("L", (near.width + 2, near.height + 2), 255)
    padded.paste(near, (1, 1))
    ImageDraw.floodfill(padded, (0, 0), 128)
    return np.array(padded)[1:-1, 1:-1] == 128


def unmix(rgb):
    diff = rgb - BG
    dist = np.max(np.abs(diff), axis=-1)
    room = np.where(diff > 0, 255.0 - BG, BG)
    alpha = np.max(np.abs(diff) / room, axis=-1)
    alpha = np.where(dist <= NOISE_LEVEL, 0.0, alpha)
    safe = np.maximum(alpha, 1e-6)[..., None]
    color = np.clip(BG + diff / safe, 0, 255)

    out = outside(dist)
    color = np.where(out[..., None], color, rgb)
    alpha = np.where(out, alpha, 1.0)
    return color, alpha


def main():
    frames = decode(SRC)
    unmixed = [unmix(f) for f in frames]
    mask = np.any(np.stack([a > 0 for _, a in unmixed]), axis=0)
    ys, xs = np.nonzero(mask)
    y0, y1 = max(ys.min() - MARGIN, 0), min(ys.max() + MARGIN + 1, mask.shape[0])
    x0, x1 = max(xs.min() - MARGIN, 0), min(xs.max() + MARGIN + 1, mask.shape[1])

    for old in OUT.glob("frame-*.png"):
        old.unlink()
    for i, (color, alpha) in enumerate(unmixed):
        rgba = np.dstack([color, alpha[..., None] * 255.0])[y0:y1, x0:x1]
        Image.fromarray(rgba.round().astype(np.uint8), "RGBA").save(OUT / f"frame-{i}.png", optimize=True)

    print(f"{len(frames)} frames, crop {x1 - x0}x{y1 - y0} at ({x0},{y0}) of {mask.shape[1]}x{mask.shape[0]}")


if __name__ == "__main__":
    sys.exit(main())
