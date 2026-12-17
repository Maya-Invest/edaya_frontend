"""Local inbox QA data for edaya_backend_rust's disposable Miniflare worker.

Run after building the Rust fixtures worker. No messages are sent and the
original demo, user preview and other workers are left untouched.
"""

import json
import os
from pathlib import Path
import subprocess
import tempfile


def populate(data):
    school = data['schools'][0]
    owner = next(p for p in school['profiles']
                 if p['kind'] == 'staff' and p['subjectId'] == '$account:0')
    school['deliveries'] = []
    for i in range(55):
        stamp = f'2026-09-08T09:{59-i:02d}:00.000Z'
        clock = {'createdAt': stamp, 'updatedAt': stamp}
        message = {
            **clock, 'schoolId': owner['schoolId'], 'subjectId': owner['subjectId'],
            'recipientKind': 'staff', 'recipientId': owner['actorId'],
            'id': f'notice:staff%3A{i}', 'sourceKey': f'briefing-{i}',
            'title': ['Réunion pédagogique', 'Bulletin disponible',
                      'Permanence du vendredi'][i % 3] + f' · {i+1:02d}',
            'body': 'Rendez-vous en salle B à 14 h.\nMerci de préparer les dossiers.',
            'status': 'sent', 'sentAt': stamp, 'eventKey': 'calendar.event_reminder',
        }
        if i % 3 == 1:
            message.update(status='read', readAt=stamp)
        if i % 4 == 2:
            message.update(announcementId=f'withdrawn-{i}', eventKey='announcement.published')
        if i == 54:
            message.update(eventKey='conversation.message')
        item = {'message': message}
        if i == 0:
            attempt = {
                **clock, 'attemptId': 'trial-1', 'method': 'email', 'status': 'sent',
                'providerMessageId': 'provider-1', 'receipts': [{
                    'providerMessageId': 'provider-1', 'status': 'delivered',
                    'occurredAt': stamp,
                }],
            }
            item['trail'] = {
                'job': {**clock, 'status': 'sent'},
                'snapshot': {'language': 'fr', 'title': message['title'], 'body': message['body']},
                'channels': [{
                    'subjectId': owner['subjectId'], 'channel': 'email',
                    'status': 'sent', 'destination': 'recipient@example.test',
                    'attempts': [attempt],
                }],
            }
        school['deliveries'].append(item)


def main():
    rust = Path(__file__).resolve().parents[4] / 'edaya_backend_rust'
    fixture = Path('testing/backend/fixtures/demo.json')
    data = json.loads((rust / fixture).read_text())
    populate(data)
    with tempfile.TemporaryDirectory(prefix='staff-inbox-') as directory:
        root = Path(directory)
        # xtask resolves all of its relative paths from the manifest directory.
        manifest = root / 'tooling/xtask'
        manifest.mkdir(parents=True)
        for relative in ['apps/cloudflare/wrangler.staging.jsonc', 'contracts/openapi.json',
                         'tooling/cloudflare', '.local/worker']:
            link = root / relative
            link.parent.mkdir(exist_ok=True, parents=True)
            link.symlink_to(rust / relative)
        (root / fixture).parent.mkdir(parents=True)
        (root / fixture).write_text(json.dumps(data))
        subprocess.run([rust / 'target/debug/xtask', 'serve', '--demo', '--reuse-build',
                        '--label', 'staff-inbox', '--port', '14982'],
                       env=dict(os.environ, CARGO_MANIFEST_DIR=str(manifest)), check=True)


if __name__ == '__main__':
    main()
