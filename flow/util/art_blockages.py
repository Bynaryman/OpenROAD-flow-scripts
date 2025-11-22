#!/usr/bin/env python3
"""
Convert a bitmap into placement/routing blockage spans that can be replayed
inside OpenROAD. The script samples the image on a configurable grid, applies
threshold/invert/flip controls, emits a compact text description of the spans,
and optionally saves a preview bitmap for quick inspection.
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path
from typing import Iterable, List, Sequence, Tuple

try:
    from PIL import Image, ImageDraw, ImageOps, ImageStat
except ImportError as exc:  # pragma: no cover
    raise SystemExit(
        "art_blockages.py requires Pillow. Install it in the flow environment."
    ) from exc


Span = Tuple[int, int, int]


def clamp(value: float, low: float, high: float) -> float:
    return max(low, min(high, value))


def parse_layers(entries: Sequence[str]) -> List[str]:
    layers: List[str] = []
    for entry in entries:
        for token in entry.split(","):
            token = token.strip()
            if not token:
                continue
            if token not in layers:
                layers.append(token)
    return layers


def build_arg_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Convert a bitmap into OpenROAD blockage spans."
    )
    parser.add_argument("--image", required=True, help="PNG/JPG input image.")
    parser.add_argument(
        "--grid",
        type=int,
        default=40,
        help="Number of grid columns to sample (rows follow the aspect ratio).",
    )
    parser.add_argument(
        "--threshold",
        type=int,
        default=128,
        help="Luminance threshold [0..255]. Pixels brighter than the threshold are selected.",
    )
    parser.add_argument(
        "--invert",
        action="store_true",
        default=False,
        help="Invert the selection (treat dark pixels as blockages).",
    )
    parser.add_argument(
        "--area-pct",
        type=float,
        default=20.0,
        help="Percentage of the core bbox covered by the art footprint.",
    )
    parser.add_argument(
        "--mode",
        choices=["soft", "hard", "route"],
        default="soft",
        help="Blockage type: placement soft/hard or routing.",
    )
    parser.add_argument(
        "--route-layer",
        action="append",
        default=[],
        help="Routing layer name (may be repeated).",
    )
    parser.add_argument(
        "--route-layers",
        action="append",
        default=[],
        help="Comma separated routing layer list (may be repeated).",
    )
    parser.add_argument(
        "--flip-y",
        dest="flip_y",
        action="store_true",
        default=True,
        help="Flip the bitmap vertically (default on).",
    )
    parser.add_argument(
        "--no-flip-y",
        dest="flip_y",
        action="store_false",
        help="Disable Y flipping if the input already matches core coordinates.",
    )
    parser.add_argument(
        "--data-file",
        required=True,
        help="Output path for the span description consumed by Tcl.",
    )
    parser.add_argument(
        "--preview",
        default=None,
        help="Optional PNG preview destination for visual inspection.",
    )
    parser.add_argument(
        "--preview-scale",
        type=int,
        default=8,
        help="Pixels per cell in the preview image.",
    )
    return parser


def sample_bitmap(
    img: Image.Image,
    cols: int,
    rows: int,
    threshold: int,
    invert: bool,
) -> Tuple[List[List[bool]], Image.Image]:
    width, height = img.size
    preview = Image.new("L", (cols, rows), 0)
    draw = ImageDraw.Draw(preview)
    grid: List[List[bool]] = [[False for _ in range(cols)] for _ in range(rows)]

    for row in range(rows):
        y0 = int(row * height / rows)
        y1 = int((row + 1) * height / rows)
        if y1 <= y0:
            continue
        for col in range(cols):
            x0 = int(col * width / cols)
            x1 = int((col + 1) * width / cols)
            if x1 <= x0:
                continue
            region = img.crop((x0, y0, x1, y1))
            lum = ImageStat.Stat(region).mean[0]
            on = lum >= threshold
            if invert:
                on = not on
            if on:
                grid[row][col] = True
                draw.point((col, row), fill=255)

    return grid, preview


def grid_to_spans(grid: Sequence[Sequence[bool]]) -> List[Span]:
    spans: List[Span] = []
    for row, values in enumerate(grid):
        col = 0
        columns = len(values)
        while col < columns:
            if not values[col]:
                col += 1
                continue
            start = col
            col += 1
            while col < columns and values[col]:
                col += 1
            spans.append((row, start, col))
    return spans


def write_data_file(
    path: Path,
    *,
    cols: int,
    rows: int,
    area_pct: float,
    mode: str,
    route_layers: Sequence[str],
    spans: Sequence[Span],
    placed_cells: int,
) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="ascii") as fh:
        fh.write("# Autogenerated by art_blockages.py\n")
        fh.write(f"cols {cols}\n")
        fh.write(f"rows {rows}\n")
        fh.write(f"area_pct {area_pct:.6f}\n")
        fh.write(f"mode {mode}\n")
        fh.write(
            "route_layers "
            + (",".join(route_layers) if route_layers else "-")
            + "\n"
        )
        fh.write(f"placed_cells {placed_cells}\n")
        for row, start, end in spans:
            fh.write(f"span {row} {start} {end}\n")


def save_preview(preview: Image.Image, path: Path, scale: int) -> None:
    if scale > 1:
        preview = preview.resize(
            (preview.width * scale, preview.height * scale), resample=Image.NEAREST
        )
    path.parent.mkdir(parents=True, exist_ok=True)
    preview.save(path, format="PNG")


def main(argv: Iterable[str] | None = None) -> int:
    parser = build_arg_parser()
    args = parser.parse_args(argv)

    if args.grid <= 0:
        parser.error("--grid must be > 0")
    if not 0 <= args.threshold <= 255:
        parser.error("--threshold must be between 0 and 255")
    if not 0.0 <= args.area_pct <= 100.0:
        parser.error("--area-pct must be within [0, 100]")

    image_path = Path(args.image)
    if not image_path.is_file():
        parser.error(f"Image not found: {image_path}")

    img = Image.open(image_path).convert("L")
    if args.flip_y:
        img = ImageOps.flip(img)

    cols = max(1, args.grid)
    rows = max(1, int(round(img.height * cols / img.width)))

    grid, preview = sample_bitmap(
        img=img,
        cols=cols,
        rows=rows,
        threshold=args.threshold,
        invert=args.invert,
    )

    spans = grid_to_spans(grid)
    placed_cells = sum(row.count(True) for row in grid)
    total_cells = rows * cols
    if placed_cells == 0:
        raise SystemExit(
            "[art-blockages] ERROR: no cells selected from the bitmap. "
            "Adjust ART_BLOCKAGE_THRESHOLD/INVERT/AREA_PCT."
        )
    if placed_cells == total_cells:
        raise SystemExit(
            "[art-blockages] ERROR: all cells selected from the bitmap. "
            "Reduce ART_BLOCKAGE_AREA_PCT, tweak threshold, or enable ART_BLOCKAGE_INVERT."
        )
    area_pct = clamp(float(args.area_pct), 0.0, 100.0)
    route_layers = parse_layers(
        [*(args.route_layer or []), *(args.route_layers or [])]
    )

    data_path = Path(args.data_file)
    write_data_file(
        data_path,
        cols=cols,
        rows=rows,
        area_pct=area_pct,
        mode=args.mode.lower(),
        route_layers=route_layers,
        spans=spans,
        placed_cells=placed_cells,
    )

    if args.preview:
        save_preview(preview, Path(args.preview), max(1, args.preview_scale))

    print(
        "[art-blockages] sampled "
        f"{image_path.name} into {cols}x{rows} grid, "
        f"{placed_cells} selected cells, mode={args.mode}, "
        f"route_layers={route_layers}"
    )
    print(f"[art-blockages] spans written to {data_path}")
    if args.preview:
        print(f"[art-blockages] preview saved to {args.preview}")

    return 0


if __name__ == "__main__":
    sys.exit(main())
