#!/usr/bin/env python3
"""Firma una IPA con zsign + perfil de aprovisionamiento.

Uso (Windows, sin Mac):
  python tools/sign_ipa.py --ipa Jarvis-unsigned.ipa \
      --p12 cert.p12 --profile profile.mobileprovision --password '***' \
      --out Jarvis-signed.ipa --require-app-group

No imprime la contraseña. Verifica que el perfil tenga App Groups y muestra el
bundle id/application-identifier antes de firmar.
"""
from __future__ import annotations

import argparse
import hashlib
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

DEFAULT_ZSCAN = Path(r"C:\Users\andres\Proyectos\ios\PrivateHypersex-ipa\signer\zsign\zsign.exe")
DEFAULT_OPENSSL = Path(r"C:\Program Files\Git\ucrt64\bin\openssl.exe")


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def read_profile(profile: Path, openssl: Path) -> dict:
    work = Path(tempfile.mkdtemp(prefix="jarvis-profile-"))
    der = work / "profile.der"
    xml = work / "profile.xml"
    der.write_bytes(profile.read_bytes())
    proc = subprocess.run(
        [str(openssl), "smime", "-inform", "der", "-verify", "-noverify",
         "-in", str(der), "-out", str(xml)],
        capture_output=True, text=True,
    )
    if not xml.exists():
        raise RuntimeError("No se pudo leer el perfil (openssl): " + (proc.stderr or "")[:200])
    plist = plistlib.loads(xml.read_bytes())
    ent = plist.get("Entitlements") or {}
    groups = ent.get("com.apple.security.application-groups") or []
    info = {
        "application_identifier": str(ent.get("application-identifier") or ""),
        "team": str((plist.get("TeamIdentifier") or [""])[0]),
        "name": str(plist.get("Name") or ""),
        "expiration": str(plist.get("ExpirationDate") or ""),
        "all_devices": bool(plist.get("ProvisionsAllDevices")),
        "app_groups": sorted(str(g) for g in groups),
        "get_task_allow": bool(ent.get("get-task-allow")),
    }
    shutil.rmtree(work, ignore_errors=True)
    return info


def _first(text: str, key: str) -> str:
    m = re.search(r"<key>" + re.escape(key) + r"</key>\s*<([^>]+)>(.*?)</\1>", text, re.S)
    return m.group(2).strip() if m else ""


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--ipa", required=True, type=Path)
    ap.add_argument("--p12", required=True, type=Path)
    ap.add_argument("--profile", required=True, type=Path)
    ap.add_argument("--password", required=True)
    ap.add_argument("--out", required=True, type=Path)
    ap.add_argument("--zsign", type=Path, default=DEFAULT_ZSCAN)
    ap.add_argument("--openssl", type=Path, default=DEFAULT_OPENSSL)
    ap.add_argument("--bundle-id", default="", help="opcional: cambiar CFBundleIdentifier")
    ap.add_argument("--require-app-group", action="store_true")
    ap.add_argument("--adhoc", action="store_true")
    args = ap.parse_args()

    for label, p in [("IPA", args.ipa), ("P12", args.p12), ("Perfil", args.profile),
                     ("zsign", args.zsign), ("openssl", args.openssl)]:
        if not p.is_file():
            print(f"FALTA {label}: {p}", file=sys.stderr)
            return 2

    info = read_profile(args.profile, args.openssl)
    print("Perfil:")
    print("  app id :", info["application_identifier"] or "(no visible)")
    print("  team   :", info["team"] or "(no visible)")
    print("  nombre :", info["name"] or "(no visible)")
    print("  expira :", info["expiration"])
    print("  empresa:", "SÍ" if info["all_devices"] else "NO (ad hoc)")
    print("  grupos :", len(info["app_groups"]))
    print("  bundle del IPA:", "se cambiará" if args.bundle_id else "sin cambio")
    if args.require_app_group and len(info["app_groups"]) == 0:
        print("ERROR: el perfil no tiene App Groups; iOS 26.7+/27 lo necesita.", file=sys.stderr)
        return 3
    if not info["all_devices"]:
        print("AVISO: perfil ad hoc: solo instala en dispositivos incluidos en el perfil.",
              file=sys.stderr)

    args.out.parent.mkdir(parents=True, exist_ok=True)
    cmd = [str(args.zsign),
           "-k", str(args.p12),
           "-m", str(args.profile),
           "-p", args.password,
           "-o", str(args.out),
           "-z", "9"]
    if args.bundle_id:
        cmd += ["-b", args.bundle_id]
    if args.adhoc:
        cmd += ["-a"]
    cmd.append(str(args.ipa))
    proc = subprocess.run(cmd, capture_output=True, text=True)
    if proc.returncode != 0 or not args.out.is_file():
        print("ERROR zsign:", (proc.stderr or proc.stdout)[-800:], file=sys.stderr)
        return 4
    print("OK:", args.out)
    print("SHA-256:", sha256(args.out).upper())
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
