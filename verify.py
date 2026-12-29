"""Checks every file against its SHA-256 hash. Needs Python 3, nothing else.

  python verify.py            check, fails when something doesn't match
  python verify.py --update   write new hashes after you changed a file
"""
import hashlib
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
MOD = "scripts/passive-dogs"
MOD_FILES = ["main.lua", "manifest.ini", "config.ini"]
SUMS = "SHA256SUMS.txt"


def sha(path):
    return hashlib.sha256((ROOT / path).read_bytes()).hexdigest()


def text(path):
    return (ROOT / path).read_bytes().decode("utf-8")


def write(path, content):
    (ROOT / path).parent.mkdir(exist_ok=True)
    (ROOT / path).write_bytes(content.encode("utf-8"))


def tracked():
    """Every file in the repository, also new ones that aren't committed yet."""
    out = subprocess.run(["git", "ls-files", "-co", "--exclude-standard"], cwd=ROOT,
                         check=True, capture_output=True, text=True).stdout
    return sorted(f for f in set(out.splitlines()) if f != SUMS and (ROOT / f).is_file())


def lines(paths):
    return "".join(f"{sha(p)}  {p}\n" for p in paths)


def row(name):
    return re.compile(r"^\| `" + re.escape(name) + r"` \| `([0-9a-f]{64})` \|$", re.M)


def version():
    return re.search(r"^version = (\S+)$", text(f"{MOD}/manifest.ini"), re.M).group(1)


def update(ver, version_list):
    readme = text("README.md")
    for name in MOD_FILES:
        readme = row(name).sub(f"| `{name}` | `{sha(f'{MOD}/{name}')}` |", readme)
    write("README.md", readme)
    write(version_list, lines(f"{MOD}/{n}" for n in MOD_FILES))
    write(SUMS, lines(tracked()))
    print(f"New hashes written for {ver}.")


def check(ver, version_list):
    errors = []
    listed = {}
    for line in text(SUMS).splitlines():
        value, path = line.split("  ", 1)
        listed[path] = value
    for path in tracked():
        if path not in listed:
            errors.append(f"{path}: not in {SUMS}")
        elif listed[path] != sha(path):
            errors.append(f"{path}: hash doesn't match {SUMS}")
    for path in listed:
        if not (ROOT / path).is_file():
            errors.append(f"{path}: in {SUMS}, but the file is missing")

    readme = text("README.md")
    for name in MOD_FILES:
        if row(name).findall(readme) != [sha(f"{MOD}/{name}")]:
            errors.append(f"{name}: hash in README.md doesn't match")

    if not (ROOT / version_list).is_file():
        errors.append(f"{version_list}: missing")
    elif text(version_list) != lines(f"{MOD}/{n}" for n in MOD_FILES):
        errors.append(f"{version_list}: doesn't match the mod files")

    if f'local VERSION = "{ver}"' not in text(f"{MOD}/main.lua"):
        errors.append(f"main.lua: version is not {ver}")
    if not re.match(rf"# Passive Dogs v{re.escape(ver)}(-beta)?\n", readme):
        errors.append(f"README.md: title doesn't name version {ver}")
    newest = re.search(r"^## \[(\d+\.\d+\.\d+)", text("CHANGELOG.md"), re.M)
    if not newest or newest.group(1) != ver:
        errors.append(f"CHANGELOG.md: newest entry is not {ver}")

    for error in errors:
        print("FAIL", error)
    print(f"{len(errors)} problems" if errors else f"PASS: {len(listed)} files, version {ver}")
    return 1 if errors else 0


if __name__ == "__main__":
    VER = version()
    LIST = f"hashes/v{VER}.txt"
    if sys.argv[1:] == ["--update"]:
        update(VER, LIST)
    elif sys.argv[1:]:
        sys.exit(__doc__)
    sys.exit(check(VER, LIST))
