#!/usr/bin/env python3
"""Cross-platform online release archive verifier for Casks/auracursor.rb.

Runs identically on Linux (`ubuntu-latest`) and macOS without requiring `plutil`,
`codesign`, or `spctl`:
1. Parses `version`, `sha256`, and interpolated `url` from `Casks/auracursor.rb`.
2. Downloads the live GitHub Release `.zip` archive and verifies its exact SHA-256.
3. Extracts `AuraCursor.app` and parses `Contents/Info.plist` via stdlib `plistlib`
   to assert `CFBundleShortVersionString`, `CFBundleVersion`, and `LSMinimumSystemVersion >= 15.0`.
4. Verifies `Contents/MacOS/AuraCursor` carries a valid Universal (`x86_64` + `arm64`) Mach-O fat header.
"""

from __future__ import annotations

import hashlib
import os
import plistlib
import re
import struct
import sys
import tempfile
import urllib.request
import zipfile


def fail(msg: str) -> "NoReturn":  # type: ignore[name-defined]
    sys.stderr.write(f"[VERIFY FAIL] {msg}\n")
    sys.exit(1)


def parse_version_tuple(raw: str) -> tuple[int, ...]:
    return tuple(int(part) for part in raw.split(".") if part.isdigit())


def main() -> None:
    cask_path = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
        os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
        "Casks",
        "auracursor.rb",
    )
    if not os.path.isfile(cask_path):
        fail(f"Cask file not found: {cask_path}")

    with open(cask_path, "r", encoding="utf-8") as fh:
        content = fh.read()

    m_ver = re.search(r'^\s*version\s+"([^"]+)"', content, flags=re.MULTILINE)
    m_sha = re.search(r'^\s*sha256\s+"([0-9a-f]{64})"', content, flags=re.MULTILINE)
    m_url = re.search(r'^\s*url\s+"([^"]+)"', content, flags=re.MULTILINE)
    if not (m_ver and m_sha and m_url):
        fail("Failed to parse version, sha256, or url stanza from Cask")

    csv_parts = m_ver.group(1).split(",")
    if len(csv_parts) != 2:
        fail(f"Expected CSV version 'X.Y,Z', got '{m_ver.group(1)}'")
    short_ver, build_ver = csv_parts[0], csv_parts[1]
    expected_sha = m_sha.group(1)

    resolved_url = (
        m_url.group(1)
        .replace("#{version.csv.first}", short_ver)
        .replace("#{version.csv.second}", build_ver)
        .replace("#{version}", m_ver.group(1))
    )
    if "#{" in resolved_url:
        fail(f"Unresolved Ruby interpolation in URL: {resolved_url}")

    print(f"--> Downloading {resolved_url} ...")
    req = urllib.request.Request(
        resolved_url,
        headers={"User-Agent": "JingYao152-homebrew-tap-ci/1.0"},
    )
    digest = hashlib.sha256()
    with tempfile.TemporaryDirectory(prefix="auracursor-cask-verify-") as tmp_dir:
        zip_path = os.path.join(tmp_dir, "release.zip")
        total_bytes = 0
        with urllib.request.urlopen(req, timeout=120) as resp, open(zip_path, "wb") as out:
            while True:
                chunk = resp.read(65536)
                if not chunk:
                    break
                digest.update(chunk)
                out.write(chunk)
                total_bytes += len(chunk)

        actual_sha = digest.hexdigest()
        if actual_sha != expected_sha:
            fail(f"SHA-256 mismatch: expected {expected_sha}, got {actual_sha}")
        print(f"[PASS] Archive SHA-256 verified ({total_bytes} bytes): {actual_sha}")

        extract_dir = os.path.join(tmp_dir, "unpacked")
        with zipfile.ZipFile(zip_path, "r") as zf:
            zf.extractall(extract_dir)

        info_plist = os.path.join(extract_dir, "AuraCursor.app", "Contents", "Info.plist")
        if not os.path.isfile(info_plist):
            fail("AuraCursor.app/Contents/Info.plist missing from release archive")

        with open(info_plist, "rb") as pf:
            plist = plistlib.load(pf)

        got_short = str(plist.get("CFBundleShortVersionString", ""))
        got_build = str(plist.get("CFBundleVersion", ""))
        min_os = str(plist.get("LSMinimumSystemVersion", ""))
        if got_short != short_ver or got_build != build_ver:
            fail(
                f"Info.plist version ({got_short},{got_build}) does not match Cask ({short_ver},{build_ver})"
            )
        if not min_os or parse_version_tuple(min_os) < (15, 0):
            fail(f"Expected LSMinimumSystemVersion >= 15.0, got '{min_os}'")
        print(
            f"[PASS] Info.plist verified: CFBundleShortVersionString={got_short}, "
            f"CFBundleVersion={got_build}, LSMinimumSystemVersion={min_os}"
        )

        bin_path = os.path.join(extract_dir, "AuraCursor.app", "Contents", "MacOS", "AuraCursor")
        if not os.path.isfile(bin_path):
            fail("AuraCursor.app/Contents/MacOS/AuraCursor executable missing")

        with open(bin_path, "rb") as bf:
            header = bf.read(64)
        if len(header) < 28:
            fail("Executable header too short")

        magic, nfat_arch = struct.unpack(">II", header[:8])
        if magic != 0xCAFEBABE or nfat_arch < 2:
            fail(f"Expected Universal Mach-O fat binary (0xCAFEBABE, >=2 slices), got magic={hex(magic)} slices={nfat_arch}")

        cputypes = set()
        for idx in range(nfat_arch):
            offset = 8 + idx * 20
            cputype = struct.unpack(">I", header[offset : offset + 4])[0]
            cputypes.add(cputype)

        # CPU_TYPE_X86_64 = 0x01000007, CPU_TYPE_ARM64 = 0x0100000C
        if not ({0x01000007, 0x0100000C} <= cputypes):
            fail(f"Universal binary missing x86_64 or arm64 slice: {[hex(x) for x in sorted(cputypes)]}")
        print("[PASS] Universal Mach-O slices verified (x86_64 + arm64)")


if __name__ == "__main__":
    main()
