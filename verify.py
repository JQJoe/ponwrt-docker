"""Validate the actual external FIT rootfs, including device-specific packages."""
import json, pathlib, subprocess, sys, tempfile
image, metadata, required = map(pathlib.Path, sys.argv[1:])
board = 'nokia_xg-040g-md-ubi'
info = json.loads(metadata.read_text())
if info['version']['board'] != board or 'nokia,xg-040g-md-ubi' not in info['supported_devices']:
    sys.exit('Unexpected board')
def number(field):
    return int(subprocess.check_output(['fdtget', '-t', 'u', image, '/images/rootfs-1', field]))
start, size = number('data-position'), number('data-size')
with image.open('rb') as f:
    if start + size > image.stat().st_size:
        sys.exit('Truncated FIT')
    f.seek(start)
    data = f.read(size)
if data[:4] != b'hsqs':
    sys.exit('Missing SquashFS')
with tempfile.TemporaryDirectory() as tmp:
    fs = pathlib.Path(tmp) / 'root.sqfs'
    fs.write_bytes(data)
    cmd = ['7zz', 'x', '-so', fs] if sys.platform == 'darwin' else ['unsquashfs', '-cat', fs]
    db = subprocess.check_output(cmd + ['lib/apk/db/installed']).decode()
actual = {line[2:] for line in db.splitlines() if line.startswith('P:')}
missing = set(required.read_text().split()) - actual
print(board, len(actual), 'installed packages')
if missing:
    sys.exit('Missing packages: ' + ', '.join(sorted(missing)))
