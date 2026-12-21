"""Compare a current Admin JSON export with the reviewed baseline. Zero remote writes."""
import argparse
import hashlib
import json
from pathlib import Path


def index(bank):
    result = {}
    for volume, questions in bank.items():
        if not questions:
            raise ValueError(f'Empty volume {volume}')
        for row in questions:
            key = (volume, row['id'])
            if not key[1] or key in result:
                raise ValueError(f'Invalid or duplicate ID {key}')
            result[key] = row
    return result


def reconcile(baseline, current, changes):
    before = index(baseline)
    fresh = index(current)
    conflicts = []
    updated = 0
    applied = 0
    for key in sorted(before.keys() - fresh.keys()):
        conflicts.append((*key, 'missing document'))
    for change in changes:
        key = (change['volume'], change['id'])
        if key not in fresh:
            continue
        original = before[key]
        row = fresh[key]
        expected = {**original, **change['after']}
        # Reviewed imports may retire a stale image link or misleading study note.
        removed = set(change.get('remove', []))
        if not removed.issubset({'image', 'keyPoints', 'examPoints'}) or removed.intersection(change['after']):
            raise ValueError(f'Invalid field removal for {key}')
        for field in removed:
            expected.pop(field, None)
        if row == expected:
            applied += 1
        elif row == original:
            for field in removed:
                row.pop(field, None)
            row.update(change['after'])
            updated += 1
        else:
            conflicts.append((*key, 'changed since review'))
    print(f'{len(fresh)} records, {updated} proposed updates, {applied} already applied, '
          f'{len(fresh.keys() - before.keys())} new records, {len(conflicts)} conflicts')
    return conflicts


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ('baseline', 'patch', 'export', 'candidate'):
        parser.add_argument(name, type=Path)
    args = parser.parse_args()
    patch = json.loads(args.patch.read_bytes())
    data = args.baseline.read_bytes()
    if hashlib.sha256(data).hexdigest() != patch['sourceBundleSha256']:
        parser.error('Baseline does not match the reviewed source')
    current = json.loads(args.export.read_bytes())
    issues = reconcile(json.loads(data), current, patch['changes'])
    if issues:
        for item in issues:
            print(*item, sep=' / ')
        parser.error('Resolve conflicts before creating a candidate')
    with args.candidate.open('x', encoding='utf-8') as output:
        json.dump(current, output, ensure_ascii=False)
