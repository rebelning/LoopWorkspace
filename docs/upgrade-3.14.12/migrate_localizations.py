"""Move fork-only .strings changes into upstream string catalogs during a merge.

Uses the preserved merge HEAD and refs/upstream/3.14.12. Does not modify the
index. A report records the catalog, locale and keys changed for review.
"""
import json
from pathlib import Path
import subprocess
import sys

repo = Path(sys.argv[1]).resolve()
target = 'refs/upstream/3.14.12'
def git(*args):
    return subprocess.check_output(['git', '-C', str(repo), *args])
base = git('merge-base', 'HEAD', target).decode().strip()
upstream_files = git('ls-tree', '-r', '--name-only', target).decode().splitlines()
catalogs = [Path(p) for p in upstream_files if p.endswith('.xcstrings')]
modified = git('diff', '--name-only', base, 'HEAD').decode().splitlines()
def strings(revision, path):
    result = subprocess.run(['git', '-C', str(repo), 'show', f'{revision}:{path}'], capture_output=True)
    if result.returncode:
        return {}
    parsed = subprocess.run(['plutil', '-convert', 'json', '-o', '-', '--', '-'], input=result.stdout, capture_output=True, check=True)
    return json.loads(parsed.stdout)

report = []
for path in modified:
    p = Path(path)
    if p.suffix != '.strings' or not p.parent.name.endswith('.lproj'):
        continue
    # Files still managed by upstream are handled by the normal three-way merge.
    if path in upstream_files:
        continue
    current = strings('HEAD', path)
    previous = strings(base, path)
    changes = {k: v for k, v in current.items() if previous.get(k) != v}
    if not changes:
        (repo/path).unlink(missing_ok=True)
        report.append({'oldFile': path, 'keys': [], 'action': 'no semantic changes'})
        continue
    scope = p.parent.parent
    candidates = [c for c in catalogs if c.stem == p.stem and c.parent in (scope, scope/'mul.lproj')]
    if scope == Path('Common') and p.stem == 'Localizable':
        candidates = [Path('Loop/Localizable.xcstrings')]
    if len(candidates) != 1:
        raise RuntimeError(f'Expected one catalog for {path}, found {candidates}')
    catalog_path = candidates[0]
    document = json.loads((repo/catalog_path).read_text())
    locale = p.parent.name.removesuffix('.lproj')
    if locale == 'Base':
        locale = document['sourceLanguage']
    for key, value in changes.items():
        entry = document['strings'].setdefault(key, {'extractionState': 'manual'})
        localized = entry.setdefault('localizations', {})
        # Fork changes are plain string values. Preserve other locales and metadata.
        localized[locale] = {'stringUnit': {'state': 'translated', 'value': value}}
    document['strings'] = dict(sorted(document['strings'].items()))
    (repo/catalog_path).write_text(json.dumps(document, ensure_ascii=False, indent=2)+'\n')
    (repo/path).unlink(missing_ok=True)
    report.append({'oldFile': path, 'catalog': str(catalog_path), 'locale': locale, 'keys': list(changes)})
print(json.dumps(report, ensure_ascii=False, indent=2))
