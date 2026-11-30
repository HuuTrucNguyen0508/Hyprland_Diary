#!/usr/bin/env python3
"""Reapply the existing Wine transparency workaround to WuWa launcher DLLs.

Only launcher_main.dll is changed. Game binaries and anti-cheat are untouched.
Every original gets a hash-specific backup before an atomic replacement.
"""
import fcntl
import hashlib
import os
from pathlib import Path
import re
import shutil
import tempfile

ROOT = Path('/mnt/games/Wuthering Waves')
ORIGINAL = b'\x12AllowsTransparency'
REPLACEMENT = b'\x09IsEnabled\x1bA\x00\x03AAAAA'


def main():
    state = Path.home() / '.local/state/wuwa'
    state.mkdir(parents=True, exist_ok=True)
    with (state / 'launcher-visibility.lock').open('a') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        versions = [p for p in ROOT.iterdir()
                    if p.is_dir() and re.fullmatch(r'\d+\.\d+\.\d+\.\d+', p.name)
                    and (p / 'launcher_main.dll').is_file()]
        if not versions:
            raise RuntimeError('No versioned WuWa launcher DLL found')
        version = max(versions, key=lambda p: tuple(map(int, p.name.split('.'))))
        dll = version / 'launcher_main.dll'
        data = dll.read_bytes()
        count = data.count(ORIGINAL)
        patched = data.count(REPLACEMENT)
        if count == 0 and patched:
            print(f'WuWa launcher {version.name}: transparency workaround already applied')
            return
        if not data.startswith(b'MZ') or not 1 <= count <= 12 or patched:
            raise RuntimeError(f'Unrecognized launcher layout in {version.name}; left unchanged')
        digest = hashlib.sha256(data).hexdigest()
        backup = dll.with_name(f'{dll.name}.before-wine-transparency-{digest[:16]}.bak')
        if backup.exists():
            if backup.read_bytes() != data:
                raise RuntimeError('Backup mismatch; left launcher unchanged')
        else:
            shutil.copy2(dll, backup)
        fixed = data.replace(ORIGINAL, REPLACEMENT)
        assert len(fixed) == len(data)
        fd, name = tempfile.mkstemp(prefix='.launcher-visibility-', dir=version)
        try:
            with os.fdopen(fd, 'wb') as stream:
                stream.write(fixed)
                stream.flush()
                os.fsync(stream.fileno())
            shutil.copystat(dll, name)
            os.replace(name, dll)
        finally:
            Path(name).unlink(missing_ok=True)
        print(f'WuWa launcher {version.name}: fixed {count} transparency records; backup {backup}')


if __name__ == '__main__':
    main()
