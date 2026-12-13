#!/usr/bin/env python3
"""Checks that the documents in docs/ cover the whole project.

Run it before a commit:  python3 tool/check_docs.py

It fails when something in the code is not written down in its document, when
a document names something that no longer exists, or when a link is broken.
It cannot tell whether the words are right; only a person can.
"""

import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DOCS = ROOT / 'docs'
problems = []


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def stems(folder, pattern):
    return sorted(p.name[: -len(p.suffix)] for p in (ROOT / folder).rglob(pattern))


def covered(what, names, doc, mark='{}'):
    """Every one of [names] must be in [doc], written as [mark]."""
    text = read(doc)
    for name in names:
        if not re.search(r'(?<![\w-])' + re.escape(mark.format(name)) + r'(?![\w-])', text):
            problems.append(f'{doc}: {what} "{name}" is missing')
    print(f'  {len(names):>3} {what}s in {doc}')


def existing(what, doc, pattern, names):
    """Everything in [doc] that matches [pattern] must still exist in the code."""
    for name in sorted(set(re.findall(pattern, read(doc), re.M))):
        if name not in names:
            problems.append(f'{doc}: {what} "{name}" is not in the code any more')


# ─── The app ──────────────────────────────────────────────────────────────────

covered('screen', stems('lib/screens', '*.dart'), 'docs/CODE_MAP.md')
covered('widget', stems('lib/widgets', '*.dart'), 'docs/CODE_MAP.md')
covered('model', stems('lib/models', '*.dart'), 'docs/CODE_MAP.md')
for folder in ('lib/services', 'lib/features', 'lib/data', 'lib/providers', 'lib/config'):
    covered(f'{folder} file', stems(folder, '*.dart'), 'docs/CODE_MAP.md')

router = read('lib/app_router.dart')
routes = set(re.findall(r"static const String \w+\s*=\s*'(/[^']+)'", router))
routes |= set(re.findall(r"path: '(/[a-z][^']*)'", router))
covered('route', sorted(routes), 'docs/CODE_MAP.md')

folders = sorted(p.name for p in ROOT.iterdir() if p.is_dir() and not p.name.startswith('.') and p.name != 'node_modules')
covered('folder', folders, 'docs/CODE_MAP.md', '{}/')

# ─── The server ───────────────────────────────────────────────────────────────

functions = set()
for path in (ROOT / 'functions/src').glob('*.ts'):
    functions |= set(re.findall(r'export const (\w+) = on[A-Z]\w+\(', path.read_text(encoding='utf-8')))
covered('function', sorted(functions), 'docs/SERVER_FUNCTIONS.md')
covered('server file', stems('functions/src', '*.ts'), 'docs/SERVER_FUNCTIONS.md', '{}.ts')
covered('server test', [s.split('.')[0] for s in stems('functions/test', '*.emulator.test.ts')], 'docs/TESTING.md', '`{}`')
existing('function', 'docs/SERVER_FUNCTIONS.md', r'(?:^\| |, )`([a-z]+[A-Z]\w+)`(?=.* \| )', functions)

rules = read('functions/src/rules.ts')
limits = re.search(r'export const DEFAULT_LIMITS: Limits = \{(.*?)\n\};', rules, re.S).group(1)
defaults = dict(re.findall(r"^\s*(\w+): ([^,\n]+),", limits, re.M))
covered('setting', sorted(defaults), 'docs/SETTINGS.md', '`{}`')
for name, shown in re.findall(r'^\| `(\w+)` \| ([^|]+?) \|', read('docs/SETTINGS.md'), re.M):
    real = defaults.get(name)
    if real is None:
        problems.append(f'docs/SETTINGS.md: setting "{name}" is not in the code any more')
        continue
    real = {'true': 'on', 'false': 'off'}.get(real, real.strip("'"))
    if shown != real:
        problems.append(f'docs/SETTINGS.md: {name} says {shown}, the code says {real}')

products = re.search(r'export const DEFAULT_PRODUCTS.*?= \{(.*?)\n\};', rules, re.S).group(1)
covered('product', re.findall(r'^\s*(nikah_\w+):', products, re.M), 'docs/features/08-premium-and-credits.md', '`{}`')

collections = set(re.findall(r'match /(\w+)/\{', read('firebase/firestore.rules'))) - {'databases'}
for path in (ROOT / 'functions/src').glob('*.ts'):
    text = path.read_text(encoding='utf-8')
    collections |= set(re.findall(r"(?:collection|collectionGroup)\('(\w+)'\)", text))
    collections |= set(re.findall(r"\.doc\(`(\w+)/", text))
covered('collection', sorted(collections), 'docs/DATABASE_SCHEMA.md')

# ─── The websites ─────────────────────────────────────────────────────────────

pages = re.findall(r'<Route path="(/[^"]*)"', read('admin/src/App.tsx'))
covered('admin page', sorted({p for p in pages if p != '/legal/:id'}), 'docs/ADMIN_GUIDE.md', '`{}`')
landing = ['/' if s == 'index' else f'/{s}' for s in stems('landing/src/pages', '*.html')]
covered('landing page', landing, 'docs/WEBSITES.md', '`{}`')
covered('public page', stems('public', '*.html'), 'docs/WEBSITES.md', '`{}.html`')
targets = [h['target'] for h in json.loads(read('firebase.json'))['hosting']]
covered('website', targets, 'docs/DEPLOYMENT.md', '`{}`')

# ─── The documents themselves ─────────────────────────────────────────────────

covered('feature file', stems('docs/features', '*.md'), 'docs/FEATURES.md', 'features/{}.md')
covered('document', [p.stem for p in DOCS.glob('*.md') if p.stem != 'README'], 'docs/README.md', '[{}.md]')

version = re.search(r'^version: (\S+)', read('pubspec.yaml'), re.M).group(1)
if f'## {version} ' not in read('CHANGELOG.md'):
    problems.append(f'CHANGELOG.md: the build {version} from pubspec.yaml is missing')

links = 0
documents = [p for p in DOCS.rglob('*.md') if 'history' not in p.parts]
documents += [ROOT / p for p in ('README.md', 'CHANGELOG.md', 'admin/README.md', 'landing/README.md', 'docs/history/README.md')]
for doc in documents:
    for target in re.findall(r'\]\(([^)\s]+)\)', doc.read_text(encoding='utf-8')):
        if re.match(r'[a-z]+:|#', target):
            continue
        links += 1
        if not (doc.parent / target.split('#')[0]).exists():
            problems.append(f'{doc.relative_to(ROOT)}: the link {target} does not open')
print(f'  {links:>3} links in {len(documents)} documents')

# Every code name written in `backticks` must be somewhere in the code.
CODE = {'.dart', '.ts', '.tsx', '.js', '.cjs', '.mjs', '.json', '.rules', '.yaml', '.html', '.css', '.kts', '.xml', '.swift', '.plist'}
tracked = subprocess.run(['git', 'ls-files', '-co', '--exclude-standard'], cwd=ROOT, capture_output=True, text=True, check=True)
code = [ROOT / f for f in tracked.stdout.splitlines() if Path(f).suffix in CODE]
words = set(re.findall(r'\w+', '\n'.join(p.read_text(encoding='utf-8', errors='ignore') for p in code if p.is_file())))
names = 0
for doc in documents:
    if 'history' in doc.parts or doc.name == 'CHANGELOG.md':
        continue
    prose = re.sub(r'```.*?```', '', doc.read_text(encoding='utf-8'), flags=re.S)
    for name in sorted(set(re.findall(r'`([A-Za-z]\w*[A-Za-z0-9])(?:\(\))?`', prose))):
        if not (re.search(r'[a-z][A-Z]|_', name) or name.isupper()):
            continue  # A plain word, not a code name.
        names += 1
        if name not in words:
            problems.append(f'{doc.relative_to(ROOT)}: the name "{name}" is not in the code')
print(f'  {names:>3} code names in the documents')

if problems:
    print(f'\n{len(problems)} to fix:')
    for p in problems:
        print('  ' + p)
    sys.exit(1)
print('\nEverything is written down.')
