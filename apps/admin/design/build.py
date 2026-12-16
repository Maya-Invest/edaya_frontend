"""Build the self-contained EDAYA reference and Impeccable metadata."""
import argparse
import base64
import colorsys
import datetime
import hashlib
import html
import json
import re
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
APP = HERE.parent
ASSETS = APP.parents[1] / "packages/edaya_shared/assets"
OUT = APP / "build/design-pack"
TOKENS = json.loads((HERE / "tokens.json").read_text())
GUIDE = APP / "DESIGN.md"
SHELL = APP.parents[1] / "docs/specs/app-shell-spec.md"
META = APP / ".impeccable/design.json"
DIRECTORIES = {
    "tenants": "Schools", "invitations": "Creation invitations", "users": "Operators",
    "integrations": "Integrations", "support": "Support cases", "access": "Temporary access",
    "operations": "Notifications", "jobs": "Jobs", "activity": "Admin activity",
}
SCREENS = {
    **{f"{page}-{locale}": name for page, name in DIRECTORIES.items() for locale in ("en", "fr")},
    "overview-en": "Overview", "overview-fr": "Overview", "settings-fr": "Settings",
    "account-en": "Account", "login-fr": "Sign-in", "month-en": "Month calendar",
    "month-fr": "Month calendar", "week-en": "Week calendar", "week-fr": "Week calendar",
}
DARK = {"overview-fr", "tenants-fr", "activity-fr", "access-fr", "integrations-fr",
        "jobs-fr", "account-en", "month-fr", "week-fr"}
WIDTHS = [320, 390, 768, 951, 1024, 1179, 1440]
# Name, kind, example, purpose, background, foreground, radius, padding, type.
PARTS = {
    "button-primary": ("Primary action", "button", "Invite by email", "Lead the task.",
                       "primary", "on-primary", "control", "8px 16px", "control"),
    "button-secondary": ("Secondary action", "button", "Columns", "Adjust the view.",
                         "surface", "ink", "control", "8px 12px", "control"),
    "button-text": ("Row action", "button", "View", "Inspect a single record.",
                    "surface", "primary", "control", "6px 8px", "control"),
    "field": ("Field", "input", "School name", "Identify editable information.",
              "surface", "ink", "control", "9px 12px", "field"),
    "destination": ("Selected destination", "nav", "Schools & Organizations",
                    "Keep location visible.", "selected", "on-selected", "control",
                    "8px 12px", "control"),
    "status": ("Status", "chip", "Active", "Label a verified state.",
               "success-fill", "success", "tag", "4px 8px", "metadata"),
    "panel": ("Panel", "card", "School defaults", "Group one independent task.",
              "surface", "ink", "panel", "16px", "identity"),
}


def yaml_lines(data, indent=0):
    for key, value in data.items():
        label = " " * indent + key + ":"
        if isinstance(value, dict):
            yield label
            yield from yaml_lines(value, indent + 2)
        else:
            yield label + " " + json.dumps(value)


def px(number):
    return f"{number:g}px"


def frontmatter():
    data = {"name": "EDAYA Flutter Admin",
            "description": "A compact, bilingual workspace for platform operators.",
            "colors": TOKENS["light"], "typography": {}, "rounded": {}, "spacing": {},
            "components": {}}
    for key, role in TOKENS["type"].items():
        style = role.copy()
        style["fontSize"] = px(style["fontSize"])
        style["letterSpacing"] = px(style.pop("tracking"))
        data["typography"][key] = style
    for src, dest in [("radius", "rounded"), ("space", "spacing")]:
        data[dest] = {k: px(v) for k, v in TOKENS[src].items()}
    for key, (_, _, _, _, bg, fg, corner, padding, role) in PARTS.items():
        data["components"][key] = {
            "backgroundColor": "{colors." + bg + "}", "textColor": "{colors." + fg + "}",
            "rounded": "{rounded." + corner + "}", "padding": padding,
            "typography": "{typography." + role + "}"}
    return "---\n" + "\n".join(yaml_lines(data)) + "\n---\n\n"


def specimen(key, part):
    name, kind, text, purpose, bg, fg, radius, pad, role = part
    tag = {"nav": "button", "button": "button", "chip": "span", "card": "section",
           "input": "input"}[kind]
    cls = "ds-" + key
    element = f'<{tag} class="{cls}"'
    if kind == "input":
        element += f' aria-label="{text}" value="École des Lilas">'
    else:
        if kind == "nav":
            element += ' aria-current="page"'
        element += f">{text}</{tag}>"
    c = TOKENS["light"]
    t = TOKENS["type"][role]
    line = c["input"] if kind == "input" else c["divider"] if key in (
        "button-secondary", "panel") else "transparent"
    height = {"button": 36, "nav": 40, "input": TOKENS["size"]["target"]}.get(kind, 0)
    css = (f".{cls}{{display:inline-flex;align-items:center;box-sizing:border-box;"
           f"min-height:{height}px;max-width:100%;background:{c[bg]};color:{c[fg]};"
           f"border:1px solid {line};border-radius:{px(TOKENS['radius'][radius])};"
           f"padding:{pad};font:{t['fontWeight']} {px(t['fontSize'])}/{t['lineHeight']} "
           f"{t['fontFamily']},sans-serif}}")
    if tag in ("input", "button"):
        css += (f".{cls}:hover{{border-color:{c['input']}}}"
                f".{cls}:focus-visible{{outline:2px solid {c['focus']};outline-offset:2px}}"
                f".{cls}:active{{box-shadow:inset 0 0 0 1px currentColor}}")
    return dict(name=name, kind=kind, refersTo=key, description=purpose, html=element, css=css)


def ramp(value):
    rgb = [int(value[i:i+2], 16) / 255 for i in (1, 3, 5)]
    hue, _, saturation = colorsys.rgb_to_hls(*rgb)
    for light in (.15, .26, .38, .49, .61, .72, .84, .95):
        channels = colorsys.hls_to_rgb(hue, light, saturation)
        yield "#" + "".join(f"{round(c * 255):02X}" for c in channels)


def metadata(body):
    def bullets(after):
        block = body.split(after + "\n", 1)[1].strip().split("\n\n", 1)[0]
        return [line[2:].replace("**", "") for line in block.splitlines()]

    def extension(source, unit):
        return [dict(name=k, value=f"{v:g}{unit}") for k, v in TOKENS[source].items()]

    rules = []
    for section in ("Colors", "Layout"):
        block = body.split("## " + section + "\n")[1].split("\n## ")[0]
        for name, text in re.findall(r"\*\*The (.+?) rule\.\*\* (.+)", block):
            rules.append(dict(name="The " + name + " rule", body=text, section=section.lower()))
    roles = dict(metric="Summary count", page="Page title", section="Group heading",
                 identity="Record identity", field="Editable text", record="Data cell",
                 control="Action label", metadata="Secondary information")
    extensions = {
        "colorMeta": {k: dict(role=k, displayName=k.replace("-", " ").title(),
                              canonical=v, tonalRamp=list(ramp(v)))
                      for k, v in TOKENS["light"].items()},
        "typographyMeta": {k: dict(displayName=k.title(), purpose=roles[k]) for k in TOKENS["type"]},
        "motion": extension("motionMs", "ms"), "breakpoints": extension("breakpoints", "px"),
        "shadows": [dict(name="flat", value="none", purpose="Work surfaces")]}
    narrative = dict(northStar=body.split('North Star: "')[1].split('"')[0],
                     overview=body.split('"**\n\n')[1].split("\n\n**Key Characteristics")[0],
                     keyCharacteristics=bullets("**Key Characteristics:**"), rules=rules,
                     dos=bullets("### Do:"), donts=bullets("### Don't:"))
    return dict(schemaVersion=2, title=body.splitlines()[0][2:], extensions=extensions,
                components=[specimen(k, v) for k, v in PARTS.items()], narrative=narrative)


def synchronize(check):
    current = GUIDE.read_text()
    body = current.split("\n---\n", 1)[1].lstrip() if current.startswith("---\n") else current
    expected = frontmatter() + body
    data = metadata(body)
    old = json.loads(META.read_text()) if META.exists() else {}
    old.pop("generatedAt", None)
    if check and (expected != current or data != old):
        raise SystemExit("Design metadata is stale. Run python3 design/build.py.")
    if current != expected:
        GUIDE.write_text(expected)
    if data != old:
        data["generatedAt"] = datetime.datetime.now(datetime.timezone.utc).isoformat()
        META.parent.mkdir(exist_ok=True)
        META.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n")
    return body


def article(markdown):
    """Render the small Markdown subset used by the handbook."""
    lines, active = [], None
    in_table = False
    for raw in [*markdown.splitlines(), ""]:
        if raw.startswith("|"):
            if active:
                lines.append(f"</{active}>")
                active = None
            cells = [part.strip() for part in raw.strip("|").split("|")]
            if all(re.fullmatch(r":?-+:?", part) for part in cells):
                continue
            if not in_table:
                lines.append("<table><thead><tr>" +
                             "".join(f'<th scope="col">{html.escape(c)}</th>' for c in cells) +
                             "</tr></thead><tbody>")
                in_table = True
            else:
                lines.append("<tr>" + "".join(f"<td>{html.escape(c)}</td>" for c in cells) + "</tr>")
            continue
        if in_table:
            lines.append("</tbody></table>")
            in_table = False
        if raw.startswith("- [ ] "):
            raw = raw.replace("- [ ] ", "- ", 1)
            raw = "- CHECKBOX " + raw[2:]
        if not raw or raw.startswith("# "):
            continue
        raw = re.sub(r"\[(.+?)\]\(.+?\)", r"\1", raw)
        text = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", html.escape(raw))
        group = "ul" if raw.startswith("- ") else "ol" if re.match(r"^\d+\. ", raw) else None
        if group != active:
            if active:
                lines.append(f"</{active}>")
            if group:
                lines.append(f"<{group}>")
            active = group
        tag = "li" if group else "h3" if raw.startswith("### ") else "h2" if raw.startswith("## ") else "p"
        content = text.split(" ", 1)[1] if tag != "p" else text
        if content.startswith("CHECKBOX "):
            content = '<label><input type="checkbox">' + content[9:] + "</label>"
        lines.append(f"<{tag}>{content}</{tag}>")
    if active:
        lines.append(f"</{active}>")
    return "\n".join(lines)


def embed(path):
    return base64.b64encode(path.read_bytes()).decode("ascii")


def publish(body):
    OUT.mkdir(exist_ok=True, parents=True)
    fonts, licenses = [], []
    for font in sorted((ASSETS / "fonts").glob("*.ttf")):
        family, face = font.stem.split("-")
        weight = dict(Regular=400, Medium=500, SemiBold=600, Bold=700)[face]
        fonts.append("@font-face{font-family:" + family + ";font-weight:" + str(weight)
                     + ";src:url(data:font/ttf;base64," + embed(font) + ")}")
    for license_file in sorted((ASSETS / "fonts").glob("*OFL.txt")):
        licenses.append(license_file)
    captures = {s: {w: embed(APP / f"build/pack/{s}-{w}.png") for w in WIDTHS} for s in SCREENS}
    names = {key: f"{name} · {key[-2:].upper()} · {'Dark' if key in DARK else 'Light'}"
             for key, name in SCREENS.items()}
    # Crop the full Flutter renders in CSS using measured bounds, so comparisons
    # cannot accidentally drift to an independently maintained mock table.
    tables = {key: json.loads((APP / f"build/pack/{key}-1179-grid.json").read_text())
              for key in SCREENS if key[:-3] in DIRECTORIES}
    variables = dict(names=json.dumps(names), tables=json.dumps(tables),
                     decisions=(HERE / "decisions.html").read_text(),
                     examples=(HERE / "decisions.js").read_text(),
                     calendar=(HERE / "calendar.html").read_text().replace("@@calendarPreview@@",captures["month-en"][1179]), first=captures["tenants-en"][1179], fonts="\n".join(fonts), tokens=json.dumps(TOKENS),
                     captures=json.dumps(captures), system=article(body),
                     patterns=article((HERE / "patterns.md").read_text()),
                     contracts=article((HERE / "contracts.md").read_text()),
                     appShell=article(SHELL.read_text()),
                     calendarRules=article((HERE / "calendar.md").read_text()),
                     review=article((HERE / "page-review.md").read_text()),
                     licenses=html.escape("\n\n".join(f.read_text() for f in licenses)),
                     logo=embed(ASSETS / "brand/edaya-horizontal-couleur.png"),
                     white=embed(ASSETS / "brand/edaya-horizontal-blanc.png"))
    result = re.sub(r"@@(\w+)@@", lambda m: variables[m[1]], (HERE / "guide.html").read_text())
    book = OUT / "EDAYA-Design-Pack.html"
    book.write_text(result)
    archive = OUT.parent / "EDAYA-Design-Pack.zip"
    with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED) as package:
        package.write(book, book.name)
        package.write(SHELL, "docs/specs/app-shell-spec.md")
        for item in [GUIDE, META, APP / "PRODUCT.md", APP / "AGENTS.md", HERE / "build.py",
                     HERE / "guide.html", HERE / "tokens.json", HERE / "calendar.html",
                     HERE / "decisions.html", HERE / "decisions.js",
                     APP / "tool/design_gallery.dart",
                     *(HERE / name for name in ("README.md", "page-review.md", "contracts.md", "calendar.md", "patterns.md")),
                     *sorted((APP / "lib/design").glob("*.dart")), APP / "test/design_pack_test.dart",
                     APP / "test/admin_layout_test.dart"]:
            package.write(item, "apps/admin/" + item.relative_to(APP).as_posix())
        shared = APP.parents[1] / "packages/edaya_web_design"
        for item in [shared / "pubspec.yaml", *sorted((shared / "lib").glob("*.dart"))]:
            package.write(item, item.relative_to(APP.parents[1]).as_posix())
        identity = ASSETS.parent / "design-system"
        package.write(identity / "tokens.json", "packages/edaya_shared/design-system/tokens.json")
        for name, digest in json.loads((identity / "assets.json").read_text()).items():
            if not name.startswith(("packages/edaya_shared/assets/brand/",
                                    "packages/edaya_shared/assets/fonts/",
                                    "packages/edaya_shared/design-system/logos/")):
                continue
            path = APP.parents[1] / name
            if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
                raise ValueError("Brand asset differs from shared manifest: " + name)
            package.write(path, name)
    print(book, archive, sep="\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Verify published metadata only")
    args = parser.parse_args()
    source = synchronize(args.check)
    if not args.check:
        publish(source)
