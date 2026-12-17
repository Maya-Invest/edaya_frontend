"""Refresh Admin's full web fonts from the shared native assets."""
from hashlib import sha256
import json
from pathlib import Path

from fontTools.ttLib import TTFont

admin = Path(__file__).resolve().parents[1]
source = admin.parents[1] / "packages/edaya_shared/assets/fonts"
output = admin / "assets/fonts"
output.mkdir(parents=True, exist_ok=True)
checksums = {}
for path in sorted(source.glob("*.ttf")):
    target = output / path.with_suffix(".woff2").name
    with TTFont(path, recalcTimestamp=False) as font:
        font.flavor = "woff2"
        font.save(target)
        with TTFont(target) as web:
            assert web.getBestCmap() == font.getBestCmap()
            assert web.getGlyphOrder() == font.getGlyphOrder()
            assert web["hmtx"].metrics == font["hmtx"].metrics
    for item in (path, target):
        checksums[item.name] = sha256(item.read_bytes()).hexdigest()
(output / "checksums.json").write_text(json.dumps(checksums, indent=2) + "\n")
