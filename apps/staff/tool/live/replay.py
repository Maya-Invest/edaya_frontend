"""Replay Staff workflows against a fresh Rust demo for each suite."""
import argparse
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import tempfile

import seeds

STAFF = Path(__file__).resolve().parents[2]
RUST = Path(os.environ.get('EDAYA_RUST_ROOT', STAFF.parents[2] / 'edaya_backend'))
DEMO = Path('testing/backend/fixtures/demo.json')
CLOUDFLARE = Path('tooling/cloudflare')
SUITES = {
    'admission': (14984, ['admission']),
    'calendars': (14980, ['calendars']),
    'routes': (14980, ['routes']),
    'lists': (14983, ['lists']),
    'changes': (14980, ['changes']),
    'families': (14982, ['communications']),
    'menu': (14980, ['menu']),
    'workspace': (14980, ['workspace', 'school', 'support']),
    'pupils': (14980, ['pupils']),
    'recovery': (14980, ['recovery']),
    'teachers': (14984, ['teachers']),
    'invitation': (14984, ['invitation']),
    'attendance': (14983, ['attendance']),
    'grading': (14982, ['grading']),
}


def prepare(root, suite):
    fixture = json.loads((RUST / DEMO).read_text())
    if suite == 'routes':
        sys.path.insert(0, str(STAFF / 'tool'))
        try:
            from inbox_fixture import populate
        finally:
            sys.path.pop(0)
        populate(fixture)
    elif suite == 'lists':
        seeds.lists(fixture)
    elif suite in ('workspace', 'pupils', 'recovery'):
        seeds.workspace(fixture, recovery=suite == 'recovery')
    elif suite == 'families':
        seeds.families(fixture)
    elif suite == 'attendance':
        seeds.attendance(fixture)
    elif suite == 'grading':
        seeds.grading(fixture)
    (root / DEMO).parent.mkdir(parents=True)
    (root / DEMO).write_text(json.dumps(fixture))
    links = ['apps/cloudflare/wrangler.staging.jsonc', 'contracts/openapi.json', '.local/worker']
    if suite == 'invitation':
        path = CLOUDFLARE / 'miniflare.mjs'
        (root / CLOUDFLARE).mkdir(parents=True)
        (root / path).write_text(seeds.invitation((RUST / path).read_text()))
        links.extend(CLOUDFLARE / name for name in ('node_modules', 'queues.mjs', 'fixture-classes.mjs'))
    else:
        links.append(CLOUDFLARE)
    for relative in links:
        link = root / relative
        link.parent.mkdir(exist_ok=True, parents=True)
        link.symlink_to(RUST / relative)


def replay(suite, route_ids=()):
    port, scripts = SUITES[suite]
    label = 'staff-qa-register' if suite == 'attendance' else 'staff-live-' + suite
    with tempfile.TemporaryDirectory(prefix=label + '-') as directory:
        root = Path(directory)
        manifest = root / 'tooling/xtask'
        manifest.mkdir(parents=True)
        prepare(root, suite)
        worker = subprocess.Popen(
            [RUST / 'target/debug/xtask', 'serve', '--demo', '--reuse-build',
             '--label', label, '--port', str(port)],
            cwd=root, env=dict(os.environ, CARGO_MANIFEST_DIR=str(manifest)),
            stdout=subprocess.PIPE, text=True, start_new_session=True,
        )
        try:
            ready = json.loads(worker.stdout.readline())
            if (not ready['ready'] or ready['url'] != f'http://127.0.0.1:{port}'
                    or root.resolve() not in Path(ready['directory']).resolve().parents):
                raise RuntimeError('Expected a new disposable loopback worker')
            print(f'Running {suite} on Rust {port}', flush=True)
            env = dict(os.environ, QA_ROSTER=ready['directory'])
            env.setdefault('STAFF_LIVE_BUILD', 'staff-live')
            args = list(route_ids)
            if suite == 'teachers':
                # The local mailbox helper needs the path in the ready event.
                event = root / 'ready.json'
                event.write_text(json.dumps(ready))
                args.append(str(event))
            for script in scripts:
                subprocess.run(['bun', f'tool/live/{script}.mjs', *args],
                               cwd=STAFF, env=env, check=True)
            print(f'Passed {suite}', flush=True)
        finally:
            if worker.poll() is None:
                os.killpg(worker.pid, signal.SIGTERM)
            worker.wait(timeout=10)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('suites', nargs='*', help=', '.join(SUITES))
    parser.add_argument('--only', nargs='+', help='Run specific route IDs in the routes suite')
    args = parser.parse_args()
    if args.only:
        if args.suites != ['routes']:
            parser.error('--only requires the routes suite')
        cases = json.loads((STAFF / 'tool/live/routes.json').read_text())
        if set(args.only) - cases.keys():
            parser.error('Unknown route ID for the routes suite')
    if set(args.suites) - SUITES.keys():
        parser.error('Unknown suite')
    for suite in args.suites or SUITES:
        replay(suite, args.only or ())
