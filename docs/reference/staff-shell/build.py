"""Build the standalone, offline Staff shell reference outside the design pack."""
import html
import importlib.util
from pathlib import Path
import re
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
DOCS = ROOT / "docs/specs"
PACK = ROOT / "apps/admin/design"
sys.dont_write_bytecode = True
loader = importlib.util.spec_from_file_location("edaya_reference", PACK / "build.py")
book = importlib.util.module_from_spec(loader)
loader.loader.exec_module(book)


def render():
    fonts = []
    for font in sorted((book.ASSETS / "fonts").glob("*.ttf")):
        family, face = font.stem.split("-")
        weight = dict(Regular=400, Medium=500, SemiBold=600, Bold=700)[face]
        fonts.append(f"@font-face{{font-family:{family};font-weight:{weight};"
                     f"src:url(data:font/ttf;base64,{book.embed(font)})}}")
    licenses = "\n\n".join(p.read_text() for p in sorted((book.ASSETS / "fonts").glob("*OFL.txt")))
    profile = (DOCS / "staff-shell-spec.md").read_text()
    rules = book.SHELL.read_text()
    ids = re.findall(r"^\| (X-[A-Z-]+) \|", profile, re.M)
    assert len(ids) == len(set(ids)) == 16
    values = dict(fonts="\n".join(fonts), css=(HERE / "shell.css").read_text(),
                  symbol=book.embed(book.ASSETS / "brand/edaya-symbole-couleur.png"),
                  behavior=(HERE / "shell.js").read_text(),
                  profile=book.article(profile), common=book.article(rules),
                  licenses=html.escape(licenses))
    result = re.sub(r"@@(\w+)@@", lambda m: values[m[1]], (HERE / "shell.html").read_text())
    assert not re.search(r"@@\w+@@", result)
    return result


if __name__ == "__main__":
    output = book.OUT / "EDAYA-Staff-Shell.html"
    content = render()
    if "--check" in sys.argv:
        if output.read_text() != content:
            raise SystemExit("Stale shell reference. Run build.py again.")
    else:
        output.parent.mkdir(parents=True, exist_ok=True)
        output.write_text(content)
    print(output)
