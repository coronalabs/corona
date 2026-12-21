"""Check actual simulator texture placement, not just the metric arithmetic."""
import argparse
import math
import re
from pathlib import Path

from PIL import Image, ImageChops, ImageFont

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--single", action="store_true",
                    help="check a corrected simulator's capture directory without an old baseline")
parser.add_argument("captures", type=Path,
                    help="directory containing before/ and after/, or the capture directory with --single")
parser.add_argument("fonts", type=Path, help="directory containing Normal.ttf and Leading.ttf")
args = parser.parse_args()
out, project = args.captures, args.fonts
cases = ("normal", "leading", "accent", "newline", "wrapped", "left", "center", "right", "normal26")
sample = "Ägj"
text = {"accent": "ÅÉgj", "normal26": "Hgj"}
fonts = {
    name: ImageFont.truetype(str(project / (name + ".ttf")), 32)
    for name in ("Normal", "Leading")
}
fonts["Normal26"] = ImageFont.truetype(str(project / "Normal.ttf"), 26)


def metrics(font):
    ascent, descent = font.getmetrics()
    return ascent, -descent, font.font.height


def ink_bounds(image):
    # Ignore near-zero resampling noise at the edges.
    return image.convert("L").point(lambda p: 255 if p > 16 else 0).getbbox()


def close(actual, expected, tol=1):
    assert abs(actual - expected) <= tol, (actual, expected, tol)


def check_run(path, corrected, label):
    results = {}
    dimensions = {
        name: tuple(map(float, (w, h, baseline)))
        for name, w, h, baseline in re.findall(
            r"\[TEXT\] (\w+) (-?[\d.]+) (-?[\d.]+) (-?[\d.]+)",
            (path / "simulator.log").read_text(errors="replace"),
        )
    }
    assert set(dimensions) == set(cases), dimensions
    for name in cases:
        file = path / (name + ".png")
        im = Image.open(file).convert("RGB")
        assert im.size == (200, 140), (file, im.size)
        w, h, offset = dimensions[name]
        font = fonts["Normal26" if name == "normal26" else "Normal" if name == "normal" else "Leading"]
        ascent, descent, advance = metrics(font)
        lines = 2 if name in ("newline", "wrapped") else 1
        expected_height = 110 if name in ("left", "center", "right") else lines * advance
        close(h, expected_height, 0)
        assert w > 0
        if name in ("left", "center", "right"):
            close(w, 160, 0)
        elif name == "wrapped":
            close(w, 80, 0)
        baseline = advance + descent
        if corrected:
            baseline = math.floor(baseline - max(0, advance - ascent + descent) / 2)
        y0 = (im.height - h) / 2
        if corrected:
            close(h / 2 - offset, baseline, 0.001)
        rows = []
        for i in range(lines):
            # Split at the line-box boundary so detached accent dots do not
            # count as separate lines.
            lo = max(0, int(y0 + i * advance))
            hi = min(im.height, math.ceil(y0 + (i + 1) * advance))
            box = ink_bounds(im.crop((0, lo, im.width, hi)))
            assert box is not None, (label, name, i)
            l, top, r, bottom = box
            top += lo
            bottom += lo
            rows.append((l, top, r, bottom))
            ink_top, ink_bottom = font.getbbox(text.get(name, sample), anchor="ls")[1::2]
            close(top, y0 + baseline + i * advance + ink_top, 1.5)
            close(bottom, y0 + baseline + i * advance + ink_bottom, 1.5)
        if lines == 2:
            close(rows[1][1] - rows[0][1], advance, 1)
            close(rows[1][3] - rows[0][3], advance, 1)
        if name in ("left", "center", "right"):
            l, _, r, _ = rows[0]
            if name == "left":
                close(l, 20, 3)
            elif name == "center":
                close((l + r) / 2, 100, 4)
            else:
                close(r, 176, 4)  # existing four-pixel right inset
        center = (rows[0][1] + rows[0][3]) / 2 - (y0 + advance / 2)
        if name in ("normal", "leading") and corrected:
            close(center, 0, 1.5)
        print(f"{label:6} {name:8} metrics={ascent},{descent},{advance} size={w:g}x{h:g}"
              f" offset={offset:g} ink={rows} first-line center delta={center:g}")
        results[name] = (im, dimensions[name], rows, center)
    return results

if args.single:
    check_run(out, corrected=True, label="single")
    print("PASS: centered leading, expected line spacing, alignment, glyph bounds and baselineOffset")
else:
    before = check_run(out / "before", corrected=False, label="before")
    after = check_run(out / "after", corrected=True, label="after")
    # The fixtures differ only by line gap. Normal glyph placement must not change.
    for name in ("normal", "normal26"):
        assert not ImageChops.difference(before[name][0], after[name][0]).getbbox(), (
            name, "zero-line-gap pixels changed")
    for name in cases:
        assert before[name][1][:2] == after[name][1][:2], (name, before[name][1], after[name][1])
        if not name.startswith("normal"):
            # The old renderer put the added leading at the top. There must be
            # a substantial displacement before the fix, not a vacuous pass.
            assert before[name][3] - after[name][3] >= 14, (name, before[name][3], after[name][3])

    # Save a compact before/after comparison with no analysis dependency.
    comparison = Image.new("RGB", (400, 140 * len(cases)))
    for i, name in enumerate(cases):
        comparison.paste(before[name][0], (0, i * 140))
        comparison.paste(after[name][0], (200, i * 140))
    comparison.save(out / "comparison.png")
    print("PASS: centered leading, unchanged zero-line-gap pixels, line spacing, alignment, glyph bounds and baselineOffset")
