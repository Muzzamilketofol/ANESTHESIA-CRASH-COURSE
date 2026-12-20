"""Validate the public staging Web SDK settings before compiling Flutter."""
import json
import os
from pathlib import Path
import re


def staging_settings(config):
    keys = ('projectId', 'apiKey', 'appId', 'messagingSenderId', 'authDomain', 'storageBucket')
    if not isinstance(config, dict) or not all(isinstance(config.get(k), str) and config[k] for k in keys):
        raise ValueError('Provide the six staging web settings listed in PREVIEW.md')
    project = config['projectId']
    if not re.fullmatch(r'[a-z][a-z0-9-]{4,28}[a-z0-9]', project) or project.startswith('demo-'):
        raise ValueError('Invalid Firebase staging project ID')
    sender = config['messagingSenderId']
    if project in ('anesthesia-crash-course', 'anesthesiacrashcourse') or sender == '55173170969':
        raise ValueError('Refusing production Firebase configuration')
    if not sender.isdigit() or not config['appId'].startswith(f'1:{sender}:web:'):
        raise ValueError('Use a single staging Firebase web app')
    if config['authDomain'] != f'{project}.firebaseapp.com' or config['storageBucket'] not in (
        f'{project}.firebasestorage.app', f'{project}.appspot.com'
    ):
        raise ValueError('Use the default staging auth domain and bucket')
    if not re.fullmatch(r'AIza[\w-]{35}', config['apiKey']) or config['apiKey'] in Path('lib/firebase_options.dart').read_text():
        raise ValueError('Use a staging web API key')
    # Only allow public SDK fields into the downloadable JavaScript.
    return {key: config[key] for key in keys}


if __name__ == '__main__':
    raw = os.getenv('FIREBASE_STAGING_WEB_CONFIG')
    if not raw:
        raise SystemExit('Set the FIREBASE_STAGING_WEB_CONFIG repository variable. See PREVIEW.md.')
    values = staging_settings(json.loads(raw))
    Path('build').mkdir(exist_ok=True)
    Path('build/staging.json').write_text(json.dumps(values))
    print(values['projectId'])
