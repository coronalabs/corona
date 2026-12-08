# Linux text baseline regression

This probe uses the actual Linux simulator and `display.save()`. It creates
two disposable copies of the installed DejaVu Sans font, changing only the
`hhea.lineGap` and `OS/2.sTypoLineGap` fields: zero and one em.
No derived font is checked in. The zero-line-gap fixture has slightly
negative effective leading after FreeType rounds the pixel metrics.

Build `Solar2DSimulator` with CMake, keeping the executable next to its
matching `Resources/` directory. On Debian, the additional test dependencies
are `xvfb`, `xauth`, `fonts-dejavu-core`, `python3-fonttools` and `python3-pil`.

For the standing regression, run only the corrected simulator:

```sh
platform/linux/test/text-baseline/run.sh --single \
  /path/to/build/Solar2DSimulator \
  /tmp/text-baseline-results
```

For before/after evidence, build the parent revision as well and run:

```sh
platform/linux/test/text-baseline/run.sh \
  /path/to/old/build/Solar2DSimulator \
  /path/to/new/build/Solar2DSimulator \
  /tmp/text-baseline-results
```

The checker uses the fixtures' FreeType metrics (via Pillow) and independently
measures the rendered pixels. It checks natural single-line text, tall
accented glyphs with descenders, an explicit newline, wrapping, and left,
center and right alignment in an explicit-height box. Text dimensions and
line advance must match the expected geometry; the first baseline reported
by `object.baselineOffset` must agree with the actual bitmap coordinates.
Each line must contain the expected full ink bounds. The representative
sample must be centered within 1.5 px in both corrected fixtures. Pair mode
also verifies unchanged dimensions, unchanged pixels for both zero-line-gap
sizes, and a substantial displacement before the fix.

The output directory contains the captured PNGs, simulator logs and
measurements. Pair mode also saves `comparison.png` (before on the left,
after on the right, in the order listed in `check.py`). To recheck saved
corrected captures, regenerate the fixtures from the same DejaVu font using
`make_fonts.py`, then run:

```sh
python3 platform/linux/test/text-baseline/check.py --single \
  /tmp/text-baseline-results/after /path/to/generated-fonts
```
