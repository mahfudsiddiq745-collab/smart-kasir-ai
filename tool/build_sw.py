#!/usr/bin/env python3
"""Mengisi daftar cache offline di build/web/sw.js."""
import hashlib
import json
import pathlib
import sys

WEB = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "build/web")


def wanted(path: str) -> bool:
    if path == "sw.js" or path.endswith((".symbols", ".map")):
        return False
    if path.startswith("canvaskit/"):
        name = path.removeprefix("canvaskit/")
        return name in ("canvaskit.js", "canvaskit.wasm") or name.startswith("chromium/")
    return not any(part.startswith(".") for part in path.split("/"))


def main() -> None:
    files = sorted(
        p.relative_to(WEB).as_posix() for p in WEB.rglob("*")
        if p.is_file() and wanted(p.relative_to(WEB).as_posix()))
    digest = hashlib.sha256()
    for name in files:
        digest.update(name.encode())
        digest.update((WEB / name).read_bytes())

    sw = WEB / "sw.js"
    text = sw.read_text(encoding="utf-8")
    old_version = "const VERSION = 'dev';"
    old_list = "const PRECACHE = [];"
    if old_version not in text or old_list not in text:
        sys.exit("Penanda di sw.js tidak ditemukan.")
    text = text.replace(old_version, f"const VERSION = '{digest.hexdigest()[:12]}';")
    text = text.replace(old_list, f"const PRECACHE = {json.dumps(files)};")
    sw.write_text(text, encoding="utf-8")
    print(f"{len(files)} file disiapkan untuk mode offline.")


if __name__ == "__main__":
    main()
