#!/usr/bin/env python3
"""Build the small CD image containing Autounattend.xml and FirstLogon.cmd."""

import sys
from pathlib import Path

import pycdlib


def main():
    root = Path(__file__).resolve().parent
    output = Path(sys.argv[1]) if len(sys.argv) > 1 else root / "oswe-autounattend.iso"

    iso = pycdlib.PyCdlib()
    iso.new(
        interchange_level=3,
        joliet=3,
        rock_ridge="1.09",
        vol_ident="OSWE_AUTO",
    )

    files = [
        ("Autounattend.xml", "/AUTOUNAT.XML;1", "/Autounattend.xml"),
        ("FirstLogon.cmd", "/FIRSTLOG.CMD;1", "/FirstLogon.cmd"),
    ]
    for source, iso_path, joliet_path in files:
        iso.add_file(
            str(root / source),
            iso_path=iso_path,
            rr_name=source,
            joliet_path=joliet_path,
        )

    iso.write(str(output))
    iso.close()
    print(f"[+] wrote {output}")


if __name__ == "__main__":
    main()
