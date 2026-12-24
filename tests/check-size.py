"""Keep generated binaries out of the source distribution."""
import subprocess
import sys

# Measure the tracked tree, independent of checkout depth or local build products.
entries = subprocess.check_output(['git', 'ls-tree', '-rlz', 'HEAD']).split(b'\0')
total = 0
large = []
for entry in filter(None, entries):
    meta, name = entry.split(b'\t', 1)
    mode, kind, oid, size = meta.split()
    if kind != b'blob':
        continue
    total += int(size)
    if int(size) > 1_000_000:
        large.append(name.decode('utf8', 'replace'))

print(f'Tracked files: {total:,} bytes')
if large or total > 8_000_000:
    sys.exit('Use release assets for large files. Tree limit 8 MB, file limit 1 MB. ' + ', '.join(large))
