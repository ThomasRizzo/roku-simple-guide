#!/usr/bin/env python3
"""Validate the packaged Roku BrightScript + SceneGraph channel ZIP."""

from __future__ import annotations

import json
import re
import struct
import subprocess
import zipfile
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ZIP_PATH = ROOT / "dist" / "roku-simple-guide.zip"

REQUIRED_MANIFEST_KEYS = {
    "title",
    "major_version",
    "minor_version",
    "build_version",
    "mm_icon_focus_hd",
    "mm_icon_focus_fhd",
    "splash_screen_hd",
    "splash_screen_fhd",
    "ui_resolutions",
}

EXPECTED_PNG_SIZES = {
    "images/channel-poster_hd.png": (290, 218),
    "images/channel-poster_fhd.png": (540, 405),
    "images/splash_hd.png": (1280, 720),
    "images/splash_fhd.png": (1920, 1080),
}

DISALLOWED_PREFIXES = ("dist/", ".git/", "scripts/", "tests/", "README.md")


def parse_manifest(text: str) -> dict[str, str]:
    result: dict[str, str] = {}
    for raw_line in text.splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#"):
            continue
        assert "=" in line, f"Malformed manifest line: {raw_line!r}"
        k, v = line.split("=", 1)
        result[k.strip()] = v.strip()
    return result


def check_png(name: str, data: bytes, expected_size: tuple[int, int]) -> None:
    assert data.startswith(b"\x89PNG\r\n\x1a\n"), f"{name}: invalid PNG signature"
    assert data[12:16] == b"IHDR", f"{name}: missing IHDR chunk"
    width, height = struct.unpack("!II", data[16:24])
    assert (width, height) == expected_size, (
        f"{name}: expected {expected_size[0]}x{expected_size[1]}, got {width}x{height}"
    )


def check_brs_syntax(name: str, text: str) -> None:
    subs = 0
    end_subs = 0
    funcs = 0
    end_funcs = 0
    whiles = 0
    end_whiles = 0
    fors = 0
    end_fors = 0

    for raw in text.splitlines():
        line = raw.split("'", 1)[0].strip().lower()
        if not line:
            continue
        if re.match(r"^sub\s+[a-z_]", line):
            subs += 1
        elif re.match(r"^end\s+sub\b", line):
            end_subs += 1
        elif re.match(r"^function\s+[a-z_]", line):
            funcs += 1
        elif re.match(r"^end\s+function\b", line):
            end_funcs += 1
        elif re.match(r"^while\b", line):
            whiles += 1
        elif re.match(r"^end\s+while\b", line):
            end_whiles += 1
        elif re.match(r"^for\b", line):
            fors += 1
        elif re.match(r"^end\s+for\b", line):
            end_fors += 1

    assert subs == end_subs, f"{name}: unbalanced sub/end sub ({subs} vs {end_subs})"
    assert funcs == end_funcs, f"{name}: unbalanced function/end function ({funcs} vs {end_funcs})"
    assert whiles == end_whiles, f"{name}: unbalanced while/end while ({whiles} vs {end_whiles})"
    assert fors == end_fors, f"{name}: unbalanced for/end for ({fors} vs {end_fors})"
    assert (subs + funcs) > 0, f"{name}: expected at least one sub or function"


def main() -> None:
    print("1. Running scripts/package.sh ...")
    subprocess.run(["bash", str(ROOT / "scripts" / "package.sh")], check=True)
    assert ZIP_PATH.is_file(), f"Missing packaged zip: {ZIP_PATH}"

    with zipfile.ZipFile(ZIP_PATH, "r") as zf:
        names = set(zf.namelist())
        print(f"2. ZIP contains {len(names)} files: {sorted(names)}")

        for bad in DISALLOWED_PREFIXES:
            leaked = [n for n in names if n == bad or n.startswith(bad)]
            assert not leaked, f"Unexpected non-channel files in ZIP: {leaked}"

        assert "manifest" in names, "manifest missing at ZIP root"
        manifest = parse_manifest(zf.read("manifest").decode("utf-8"))
        missing_keys = REQUIRED_MANIFEST_KEYS - set(manifest.keys())
        assert not missing_keys, f"Missing manifest keys: {sorted(missing_keys)}"
        print(f"3. Manifest valid ({len(manifest)} keys, title={manifest['title']!r})")

        pkg_refs: set[str] = set()
        for val in manifest.values():
            if val.startswith("pkg:/"):
                pkg_refs.add(val[len("pkg:/"):])

        xml_files = sorted(n for n in names if n.endswith(".xml"))
        assert xml_files, "No SceneGraph XML files found"
        for xf in xml_files:
            content = zf.read(xf).decode("utf-8")
            ET.fromstring(content)
            for match in re.findall(r'pkg:/([A-Za-z0-9_./-]+)', content):
                pkg_refs.add(match)
        print(f"4. Parsed {len(xml_files)} SceneGraph XML files cleanly")

        brs_files = sorted(n for n in names if n.endswith(".brs"))
        assert "source/Main.brs" in brs_files, "Missing source/Main.brs"
        for bf in brs_files:
            content = zf.read(bf).decode("utf-8")
            check_brs_syntax(bf, content)
            for match in re.findall(r'pkg:/([A-Za-z0-9_./-]+)', content):
                pkg_refs.add(match)
        print(f"5. Verified {len(brs_files)} BrightScript files cleanly")

        missing_refs = sorted(ref for ref in pkg_refs if ref not in names)
        assert not missing_refs, f"Broken pkg:/ references: {missing_refs}"
        print(f"6. All {len(pkg_refs)} pkg:/ references resolved inside ZIP")

        assert "config/channels.json" in names, "Missing config/channels.json"
        cfg = json.loads(zf.read("config/channels.json").decode("utf-8"))
        assert isinstance(cfg.get("bridgeUrl"), str) and cfg["bridgeUrl"].startswith("http"), (
            "bridgeUrl must be an http(s) URL string"
        )
        channels = cfg.get("channels")
        assert isinstance(channels, list) and len(channels) > 0, "channels must be a non-empty list"
        for i, ch in enumerate(channels):
            assert str(ch.get("number", "")).strip(), f"channels[{i}] missing number"
            assert str(ch.get("name", "")).strip(), f"channels[{i}] missing name"
        print(f"7. config/channels.json valid ({len(channels)} channels, bridgeUrl={cfg['bridgeUrl']})")

        for png_path, expected_size in EXPECTED_PNG_SIZES.items():
            assert png_path in names, f"Missing PNG asset: {png_path}"
            check_png(png_path, zf.read(png_path), expected_size)
        print(f"8. All {len(EXPECTED_PNG_SIZES)} PNG assets passed header & dimension checks")

    print("\nALL CHECKS PASSED.")


if __name__ == "__main__":
    main()
