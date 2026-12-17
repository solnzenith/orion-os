#!/bin/bash
# slim-wine.sh <folder> : takes the debugging data out of a Wine build, about two thirds of it.
# Needs binutils and the two binutils-mingw-w64 packages.
set -euo pipefail
d=$1; before=$(du -sm "$d" | cut -f1)
python3 - "$d" <<'EOF'
import concurrent.futures, os, pathlib, shutil, subprocess, sys
root, mark = pathlib.Path(sys.argv[1]), b"Wine builtin DLL\0".ljust(32, b"\0")
def slim(job):
    f, tool = job; data = f.read_bytes(); new = f.with_name(f.name + ".slim")
    try:
        if subprocess.run([tool, "--strip-debug", "-o", str(new), str(f)], capture_output=True).returncode: return 1
        b = bytearray(new.read_bytes()); at = int.from_bytes(b[60:64], "little")
        if b[:2] != b"MZ" or b[at:at + 4] != b"PE\0\0": return 1
        # Stripping rewrites the start of the file, where Wine marks the programs that are its own.
        if data[64:80] == mark[:16]:
            if at < 96: return 1
            b[64:96] = mark
        old = int.from_bytes(data[60:64], "little")
        for o in (24 + 32, 24 + 36, 24 + 70):      # section and file alignment, and the loader's flags, have to stay as they were
            n = 2 if o == 94 else 4
            if b[at + o:at + o + n] != data[old + o:old + o + n]: return 1
        new.write_bytes(b); shutil.copymode(f, new); os.replace(new, f); return 0
    finally: new.unlink(missing_ok=True)
jobs = [(f, t) for k, t in (("x86_64-windows", "x86_64-w64-mingw32-strip"), ("i386-windows", "i686-w64-mingw32-strip")) for f in root.rglob(f"{k}/*") if f.is_file() and not f.is_symlink() and f.suffix != ".a" and f.read_bytes()[:2] == b"MZ"]
with concurrent.futures.ThreadPoolExecutor(os.cpu_count()) as pool: kept = sum(pool.map(slim, jobs))
print(f"slimmed {len(jobs) - kept} Windows files, left {kept} as they were")
if not jobs or kept > len(jobs) // 10: sys.exit("E: slimming Wine went wrong")
EOF
find "$d" -type f \( -name '*.so' -o -name '*.so.*' -o -path '*/bin/*' \) -exec strip --strip-unneeded {} + 2>/dev/null || true
find "$d" -name '*.a' -delete; rm -rf "$d/include" "$d/share/man"
echo "Wine: $before MB before, $(du -sm "$d" | cut -f1) MB after"
