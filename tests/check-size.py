"""Keep generated binaries out of the source distribution."""
import subprocess
import sys

MB = 1_000_000
TREE_LIMIT = 30 * MB
FILE_LIMIT = 1 * MB

# Measure the tracked tree, independent of checkout depth or local build products.
entries = subprocess.check_output(['git', 'ls-tree', '-rlz', 'HEAD']).split(b'\0')
total = 0
large = []
for entry in filter(None, entries):
    meta, name = entry.split(b'\t', 1)
    mode, kind, oid, size = meta.split()
    if kind != b'blob':
        continue
    size = int(size)
    total += size
    if size > FILE_LIMIT:
        large.append(name.decode('utf8', 'replace'))

print(f'Tracked files: {total:,} / {TREE_LIMIT:,} bytes')
errors = []
if total > TREE_LIMIT:
    errors.append(f'Tree exceeds {TREE_LIMIT // MB} MB by {total - TREE_LIMIT:,} bytes.')
if large:
    errors.append(f'Files exceeding {FILE_LIMIT // MB} MB: ' + ', '.join(large))
if errors:
    sys.exit(' '.join(errors + ['Use release assets for large files.']))
