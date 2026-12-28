"""Compares the screenshots of a PR with its base and prints the PR comment.

Run by .github/workflows/screenshots.yml from the repository root. Reads
build/{screenshots,icons} and their -base folders, writes the names that
changed to build/changed.txt and prints the comment, grouped in
collapsible blocks by device and by part of the app.
"""

import hashlib
import os
import re
import sys

AFTER = ('build/screenshots', 'build/icons')
BEFORE = ('build/screenshots-base', 'build/icons-base')

# With this many screens or fewer, the blocks start open.
OPEN_LIMIT = 6

DEVICES = [('android', 'Móvil'), ('tv', 'Android TV'), ('windows', 'Windows')]
OTHER = 'Otras'

# The first match wins, so the more specific sections go first.
SECTIONS = [
    ('Inicio de sesión', r'login|sign-out'),
    ('Actualizaciones y cuenta', r'update|account'),
    ('Reproductor', r'player|channel-list|source-failover|epg-guide-panel'),
    ('Guía y recordatorios', r'epg'),
    ('Mi lista', r'library'),
    ('Descargas', r'downloads'),
    ('TV en directo', r'live'),
    (
        'Películas y series',
        r'movie|series|episode|trending|category|search|grid|hover|undo'
        r'|focus-detail',
    ),
]
SECTION_ORDER = [
    'TV en directo',
    'Guía y recordatorios',
    'Películas y series',
    'Mi lista',
    'Descargas',
    'Reproductor',
    'Inicio de sesión',
    'Actualizaciones y cuenta',
    OTHER,
]


def collect(folders):
    return {
        name: os.path.join(folder, name)
        for folder in folders
        if os.path.isdir(folder)
        for name in os.listdir(folder)
        if name.endswith('.png')
    }


def digest(path):
    with open(path, 'rb') as file:
        return hashlib.sha256(file.read()).hexdigest()


def device_of(name):
    return next(
        (label for prefix, label in DEVICES if name.startswith(f'{prefix}-')),
        OTHER,
    )


def section_of(name):
    return next(
        (label for label, pattern in SECTIONS if re.search(pattern, name)),
        OTHER,
    )


def natural(name):
    """Sorts 2 before 10."""
    return [int(p) if p.isdigit() else p for p in re.split(r'(\d+)', name)]


def group(names):
    """Returns {device: {section: [names]}} in display order."""
    devices = {}
    for name in sorted(names, key=natural):
        sections = devices.setdefault(device_of(name), {})
        sections.setdefault(section_of(name), []).append(name)
    order = [label for _, label in DEVICES] + [OTHER]
    return {
        device: {s: devices[device][s] for s in SECTION_ORDER
                 if s in devices[device]}
        for device in order
        if device in devices
    }


def details(title, count, is_open, tag='b'):
    # The blank line after the summary lets GitHub read Markdown inside.
    state = ' open' if is_open else ''
    return f'<details{state}><summary><{tag}>{title} ({count})</{tag}></summary>\n'


def comment(changed, before, *, pr, sha, base_sha, repo):
    def cell(side, name):
        # An HTML table with 50% columns and full-width images: a Markdown
        # table shares the width by content and «Antes» comes out smaller.
        return (
            f'<img alt="{side}" width="100%" src="https://github.com/{repo}'
            f'/blob/ci/screenshots/pr-{pr}/{side}/{name}?raw=true&v={sha}">'
        )

    lines = [f'<!-- screenshots:{pr} -->', '## Capturas', '']
    base = f'`{base_sha[:7]}`'
    if not changed:
        lines.append(
            f'Sin cambios visuales respecto a la base ({base}): '
            'ninguna pantalla difiere.'
        )
        return '\n'.join(lines)

    is_open = len(changed) <= OPEN_LIMIT
    screens = 'pantalla cambia' if len(changed) == 1 else 'pantallas cambian'
    lines.append(
        f'{len(changed)} {screens} respecto a la base ({base}). '
        'Despliega cada parte para ver el antes y el después.'
    )
    for device, sections in group(changed).items():
        total = sum(len(names) for names in sections.values())
        # Big title and indented content, to tell a device from its sections.
        lines += ['', details(device, total, is_open, 'h2'), '<blockquote>', '']
        for section, names in sections.items():
            lines += [details(section, len(names), is_open)]
            for name in names:
                old = cell('before', name) if name in before else '— (nueva)'
                lines += [
                    f'#### `{name[:-4]}`',
                    '<table><tr><th width="50%">Antes</th>'
                    '<th width="50%">Después</th></tr><tr>'
                    f'<td width="50%" valign="top">{old}</td>'
                    f'<td width="50%" valign="top">{cell("after", name)}</td>'
                    '</tr></table>',
                    '',
                ]
            lines += ['</details>', '']
        lines += ['</blockquote>', '</details>']
    return '\n'.join(lines)


def main():
    after, before = collect(AFTER), collect(BEFORE)
    changed = [
        name for name in sorted(after)
        if name not in before or digest(after[name]) != digest(before[name])
    ]
    with open('build/changed.txt', 'w', encoding='utf-8') as file:
        file.writelines(f'{name}\n' for name in changed)
    sys.stdout.reconfigure(encoding='utf-8')
    print(comment(
        changed,
        before,
        pr=os.environ['PR'],
        sha=os.environ['SHA'],
        base_sha=os.environ['BASE_SHA'],
        repo=os.environ['GITHUB_REPOSITORY'],
    ))


if __name__ == '__main__':
    main()
