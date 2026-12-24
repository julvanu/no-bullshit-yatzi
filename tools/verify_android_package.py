#!/usr/bin/env python3
"""Checks an exported APK or AAB for Google Play's 16 KB page size requirement.

- Every native library (lib/<abi>/*.so) must have ELF LOAD segments aligned to at least 16 KB.
- Uncompressed native libraries in an APK must start at a 16 KB boundary inside the ZIP.
- An APK must contain arm64-v8a libraries (64-bit requirement).

Usage: tools/verify_android_package.py build/android/game-debug.apk
"""

import struct
import sys
import zipfile

PAGE = 16 * 1024


def elf_load_alignments(data: bytes) -> list[int]:
    if data[:4] != b"\x7fELF" or data[4] != 2:  # 64-bit ELF only
        return []
    endian = "<" if data[5] == 1 else ">"
    e_phoff = struct.unpack_from(endian + "Q", data, 0x20)[0]
    e_phentsize, e_phnum = struct.unpack_from(endian + "HH", data, 0x36)
    alignments = []
    for i in range(e_phnum):
        offset = e_phoff + i * e_phentsize
        p_type = struct.unpack_from(endian + "I", data, offset)[0]
        if p_type == 1:  # PT_LOAD
            alignments.append(struct.unpack_from(endian + "Q", data, offset + 0x30)[0])
    return alignments


def data_offset(archive: zipfile.ZipFile, info: zipfile.ZipInfo) -> int:
    archive.fp.seek(info.header_offset)
    header = archive.fp.read(30)
    name_length, extra_length = struct.unpack_from("<HH", header, 26)
    return info.header_offset + 30 + name_length + extra_length


def main() -> int:
    if len(sys.argv) != 2:
        print(__doc__)
        return 2
    path = sys.argv[1]
    problems = []
    libraries = 0
    with zipfile.ZipFile(path) as archive:
        is_apk = path.endswith(".apk")
        for info in archive.infolist():
            name = info.filename
            if not name.endswith(".so") or "/lib/" not in "/" + name:
                continue
            libraries += 1
            for alignment in elf_load_alignments(archive.read(info)):
                if alignment < PAGE:
                    problems.append(f"{name}: LOAD segment aligned to {alignment} bytes")
                    break
            if is_apk and info.compress_type == zipfile.ZIP_STORED:
                if data_offset(archive, info) % PAGE != 0:
                    problems.append(f"{name}: not 16 KB aligned inside the APK (zipalign -P 16)")
        if is_apk and not any(n.startswith("lib/arm64-v8a/") for n in archive.namelist()):
            problems.append("no arm64-v8a libraries (64-bit is required)")
    for problem in problems:
        print(f"FAIL {problem}")
    if problems:
        return 1
    print(f"OK {libraries} native libraries ready for 16 KB page sizes")
    return 0


if __name__ == "__main__":
    sys.exit(main())
