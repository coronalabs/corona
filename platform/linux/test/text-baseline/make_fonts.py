"""Generate disposable fixtures from the locally installed DejaVu Sans font."""
import sys
from pathlib import Path
from fontTools.ttLib import TTFont

source, output = sys.argv[1:]
for name, gap in (("Normal", 0), ("Leading", 1)):
    font = TTFont(source)
    leading = gap * font["head"].unitsPerEm
    font["hhea"].lineGap = leading
    font["OS/2"].sTypoLineGap = leading
    font.save(Path(output) / (name + ".ttf"))
