"""Check the sibling source trees locally. No download or production requests."""
from collections import defaultdict
from urllib.parse import quote
import argparse
import json
from pathlib import Path
import re
import os
import subprocess

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--report', type=Path, help='Write a Markdown source map to this file')
args = parser.parse_args()
root = Path(__file__).resolve().parents[3]
web = Path(os.environ.get("EDAYA_LEGACY_ROOT", root.parent / "edaya_frontend_legacy"))
rust = Path(os.environ.get("EDAYA_RUST_ROOT", root.parent / "edaya_backend"))
src = web / "apps/webapp/src"
routes = src / "routes"
schema = json.loads((rust / "contracts/openapi.json").read_text())
commit = subprocess.check_output(["git", "-C", rust, "rev-parse", "HEAD"], text=True).strip()
clients = [json.loads((repo / ".generated/client.json").read_text()) for repo in (root, web)]
if any(c["backendCommit"] != commit for c in clients) or len({c["schemaFingerprint"] for c in clients}) != 1:
    raise SystemExit("Check the Rust commit and regenerate both clients before comparing.")
print("Rust", commit, clients[0]["schemaFingerprint"])
surface = (root / "packages/edaya_api_client/lib/src/generated/school_client_surface.dart").read_text()
operations = {op.get("operationId") for path in schema["paths"].values()
              for op in path.values() if isinstance(op, dict)}
calls = set()
pages = defaultdict(list)
flags = defaultdict(list)
subcalls = defaultdict(set)
for file in sorted(src.rglob("*")):
    if file.suffix not in {".ts", ".svelte"} or file.name.endswith(".d.ts"):
        continue
    body = file.read_text()
    invoked = set(re.findall(r"\.(queries|commands)\.(\w+)\s*\(", body))
    calls.update(invoked)
    if routes in file.parents:
        subcalls[file.parent.relative_to(routes)].update(invoked)
    if file.name in {"+page.ts", "+page.svelte"}:
        pages[file.parent.relative_to(routes)].append(file.suffix)
    if file.suffix == ".svelte":
        for i, line in enumerate(body.splitlines(), 1):
            if re.search(r'presentation="task"|w-screen|\breadonly=|disabled=\{(?:true|!!|!can)', line):
                flags[file].append(i)
                print(f"Inspect {file.relative_to(src)}:{i}")
bound = {name for group, name in calls if f"{group}.{name}" in operations}
missing = sorted(name for name in bound if not re.search(r"\b" + name + r"\(", surface))
print(len(bound), "distinct directly called Rust queries and commands. Missing in Dart", missing)
other = sorted(f"{kind}.{name}" for kind, name in calls if f"{kind}.{name}" not in operations)
print(len(other), "local or unclassified method names outside the OpenAPI count")
print(len(pages), "page directories")
for page, types in sorted(pages.items()):
    print(page, " ".join(types))
if missing:
    raise SystemExit(1)


if args.report:
    # Link a flagged implementation to its closest source page. Shared UI and
    # ancestor layouts stay in their own list so they cannot be mistaken for
    # one feature's exclusive implementation.
    def owner(path):
        return next((parent for parent in [path, *path.parents]
                     if parent in pages and parent != Path('.')), None)

    def link(path, line=None):
        label = path.name + (f" L{line}" if line else "")
        target = quote(os.path.relpath(path, args.report.resolve().parent))
        return f"[{label}]({target}" + (f"#L{line}" if line else "") + ")"

    local = defaultdict(set)
    for path, methods in subcalls.items():
        for kind, name in methods:
            if f"{kind}.{name}" in operations:
                local[owner(path)].add(name)
    inspect = defaultdict(list)
    for file, lines in flags.items():
        key = owner(file.parent.relative_to(routes)) if routes in file.parents else None
        inspect[key].extend(link(file, line) for line in lines)
    output = [
        "# Staff source map",
        "",
        "Regenerate from the mobile root with `python3 apps/staff/tool/review.py --report docs/reference/staff-source-map.md`.",
        "Use the [pre-port decisions](staff-pre-port.md) alongside this index. Each row is a source directory, including loaders and redirects. Route groups in parentheses do not appear in the browser URL.",
        "",
        "The scan assigns direct Rust calls and potential field or overlay issues to the nearest page directory. A dash means no local match. Shared layouts, services, indirect calls, duplicate content, grants and visible behavior require separate review. A flag can also be an appropriate temporary lock on an editor.",
        "",
        "| Route directory | Entry points | Local Rust operations | Inspect before porting |",
        "|---|---|---|---|",
    ]
    for page, types in sorted(pages.items()):
        entries = " · ".join(link(routes / page / ("+page" + suffix)) for suffix in sorted(types))
        methods = ", ".join(f"`{k}`" for k in sorted(local[page])) or "—"
        spots = ", ".join(inspect[page]) or "—"
        output.append(f"| `{page}` | {entries} | {methods} | {spots} |")
    output.extend(["", "## Shared candidates", "", *("- " + item for item in inspect[None])])
    output.extend(["", "## Other call names", "",
        "These methods match the call syntax but have no direct OpenAPI operation of the same name. Trace the feature adapters before inferring backend gaps.", "",
        *("- `" + name + "`" for name in other)])
    args.report.write_text("\n".join(output) + "\n")
