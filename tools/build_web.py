"""Builds the web version into build/web.

    python tools/build_web.py [--folder duel-companion]

The folder is the one in its address, if it is not at the top of a site.

Flutter builds the app. This adds the list of its files to the service worker,
so a browser keeps the whole app and opens it without a connection.
"""

import argparse
import hashlib
import json
import pathlib
import re
import shutil
import subprocess

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / 'build' / 'web'

# Drawing engines for modes that this app does not use, and debug files.
UNUSED = [
    'canvaskit/skwasm*',
    'canvaskit/wimp*',
    'canvaskit/experimental_webparagraph',
    '**/*.symbols',
    'flutter_service_worker.js',
    '.last_build_id',
]

# Large and optional files, which are kept when a browser asks for them.
ON_DEMAND = ('canvaskit/', 'assets/NOTICES')


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--folder', default='')
    folder = parser.parse_args().folder.strip('/')
    subprocess.run(
        [shutil.which('flutter'), 'build', 'web', '--release',
         '--no-web-resources-cdn', '--no-wasm-dry-run',
         '--base-href', f'/{folder}/' if folder else '/'],
        cwd=ROOT, check=True)

    for pattern in UNUSED:
        for path in OUT.glob(pattern):
            shutil.rmtree(path) if path.is_dir() else path.unlink()

    names = sorted(
        path.relative_to(OUT).as_posix()
        for path in OUT.rglob('*') if path.is_file())
    total = hashlib.sha256()
    for name in names:
        total.update(name.encode() + (OUT / name).read_bytes())
    # The page itself is asked for by its folder.
    files = ['./'] + [
        name for name in names
        if name not in ('index.html', 'sw.js')
        and not name.startswith(ON_DEMAND)]

    worker = OUT / 'sw.js'
    text = worker.read_text('utf8')
    for name, value in (('version', total.hexdigest()[:12]), ('files', files)):
        text, count = re.subn(
            rf"^const {name} = .*;$",
            lambda _: f'const {name} = {json.dumps(value)};',
            text, flags=re.M)
        assert count == 1, name
    worker.write_text(text, 'utf8', newline='\n')

    size = sum((OUT / name).stat().st_size for name in names)
    print(f'{len(names)} files, {size / 1e6:.1f} MB, kept at once: {len(files)}')


if __name__ == '__main__':
    main()
