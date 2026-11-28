#!/usr/bin/env python3
"""Calcula el SHA-256 de las secciones de código de un Mach-O arm64 y lo
inyecta en el Info.plist de la app (`JarvisTextSHA256`).

Objetivo anti-parche: el re-firmado (ESign/GBox) NO modifica los bytes de las
secciones `__TEXT,__text` / `__TEXT_EXEC,__text`; solo cambia cabecera/load
commands y la firma. Si un atacante parchea el binario (NOPs, saltos, cambios
en el código), el hash deja de coincidir y la app puede detectarlo en runtime.

Uso:
    python macho_text_hash.py <ruta_al_ejecutable> <ruta_Info.plist> [--sections "a,b;c,d"]

Salida: JSON con hash, secciones y tamaños. Exit 0 si inyecta correctamente.
"""
from __future__ import annotations

import hashlib
import json
import plistlib
import struct
import sys
from pathlib import Path

MH_MAGIC_64 = 0xFEEDFACF
FAT_MAGIC = 0xCAFEBABE
FAT_MAGIC_64 = 0xCAFEBABF
LC_SEGMENT_64 = 0x19
CPU_TYPE_ARM64 = 0x0100000C
CPU_TYPE_ARM64_32 = 0x0200000C
CPU_TYPE_ARM64E = 0x0100000C  # igual cputype, distinto subtipo


def _sections(macho: bytes) -> tuple[list[tuple[str, str, int, int]], bytes]:
    """Devuelve ([(segname, sectname, offset, size)], slice_arm64) del Mach-O."""
    if len(macho) < 32:
        raise SystemExit("binario demasiado pequeño")
    magic = struct.unpack_from("<I", macho, 0)[0]
    if magic in (FAT_MAGIC, FAT_MAGIC_64):
        count = struct.unpack_from(">I", macho, 4)[0]
        base = 8 if magic == FAT_MAGIC else 8
        chosen = None
        for index in range(count):
            cputype, _cpusubtype, offset, size, _align = struct.unpack_from(
                ">IIIII", macho, base + index * (20 if magic == FAT_MAGIC else 32)
            )
            if cputype in (CPU_TYPE_ARM64, CPU_TYPE_ARM64_32):
                chosen = (offset, size)
                break
        if chosen is None:
            raise SystemExit("no hay slice arm64 en el binario fat")
        offset, size = chosen
        macho = macho[offset:offset + size]
        magic = struct.unpack_from("<I", macho, 0)[0]
    if magic != MH_MAGIC_64:
        raise SystemExit("no es un Mach-O 64 little-endian (magic 0x%08X)" % magic)

    ncmds = struct.unpack_from("<I", macho, 16)[0]
    sizeofcmds = struct.unpack_from("<I", macho, 20)[0]
    cursor = 32
    end = min(32 + sizeofcmds, len(macho))
    found: list[tuple[str, str, int, int]] = []
    while cursor + 8 <= end and len(found) < 64:
        cmd, cmdsize = struct.unpack_from("<II", macho, cursor)
        if cmdsize < 8 or cursor + cmdsize > end:
            break
        if cmd == LC_SEGMENT_64 and cmdsize >= 72:
            segname = macho[cursor + 8:cursor + 24].split(b"\x00", 1)[0].decode("ascii", "replace")
            nsects = struct.unpack_from("<I", macho, cursor + 64)[0]
            for index in range(nsects):
                sect = cursor + 72 + index * 80
                if sect + 80 > cursor + cmdsize:
                    break
                sectname = macho[sect:sect + 16].split(b"\x00", 1)[0].decode("ascii", "replace")
                if sectname not in ("__text", "text"):
                    continue
                if segname not in ("__TEXT", "__TEXT_EXEC"):
                    continue
                offset = struct.unpack_from("<I", macho, sect + 48)[0]
                size = struct.unpack_from("<Q", macho, sect + 40)[0]
                if offset > 0 and size > 0 and offset + size <= len(macho):
                    found.append((segname, sectname, offset, size))
        cursor += cmdsize
    return found, macho


def check_mode(executable: Path, plist_path: Path) -> int:
    """Verifica que el hash del binario coincide con JarvisTextSHA256 del plist."""
    if "--check" in argv:
        return check_mode(executable, plist_path)

    data = executable.read_bytes()
    sections, slice_data = _sections(data)
    if not sections:
        print("ERROR CHECK: no hay secciones de código", file=sys.stderr)
        return 1
    digest = hashlib.sha256()
    for segname, sectname, offset, size in sections:
        digest.update(slice_data[offset:offset + size])
    actual = digest.hexdigest()
    with plist_path.open("rb") as handle:
        info = plistlib.load(handle)
    expected = str(info.get("JarvisTextSHA256") or "").lower()
    ok = bool(expected) and actual == expected
    print(json.dumps({"check": "ok" if ok else "MISMATCH", "expected": expected,
                      "actual": actual}, ensure_ascii=False))
    return 0 if ok else 1


def main(argv: list[str]) -> int:
    if len(argv) < 3:
        print("uso: macho_text_hash.py <executable> <Info.plist> [--check] [--sections s1,s2;...]", file=sys.stderr)
        return 2
    executable = Path(argv[1])
    plist_path = Path(argv[2])
    if not executable.is_file():
        print("no existe el ejecutable:", executable, file=sys.stderr)
        return 1
    if not plist_path.is_file():
        print("no existe el Info.plist:", plist_path, file=sys.stderr)
        return 1

    data = executable.read_bytes()
    sections, slice_data = _sections(data)
    if not sections:
        print("ERROR: no se encontró ninguna sección __TEXT,__text ni __TEXT_EXEC,__text", file=sys.stderr)
        return 1

    digest = hashlib.sha256()
    used: list[str] = []
    total = 0
    for segname, sectname, offset, size in sections:
        digest.update(slice_data[offset:offset + size])
        used.append("%s,%s" % (segname, sectname))
        total += size
    text_hash = digest.hexdigest()
    sections_label = ";".join(used)

    with plist_path.open("rb") as handle:
        info = plistlib.load(handle)
    info["JarvisTextSHA256"] = text_hash
    info["JarvisTextSections"] = sections_label
    with plist_path.open("wb") as handle:
        plistlib.dump(info, handle, fmt=plistlib.FMT_BINARY)

    print(json.dumps({
        "ok": True,
        "sha256": text_hash,
        "sections": sections_label,
        "bytes_hashed": total,
        "executable": str(executable),
    }, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
