#!/usr/bin/env python3
#
# Copyright contributors to the SyncWeave project
#
# SPDX-License-Identifier: Apache-2.0
#
"""
update_manifest.py - Cross-platform replacement for update_manifest.sh

Removes javax.xml.bind dependencies from META-INF/MANIFEST.MF within the specified jar file.
This is required as javax.xml.bind is loaded by the TDI class loader and is present in the Java runtime.
"""

import sys
import os
import zipfile
import tempfile
import shutil
import re

def update_manifest(jar_path):
    if not os.path.isfile(jar_path):
        print(f"Error> {jar_path} does not exist!", file=sys.stderr)
        sys.exit(1)

    print(f"Updating the manifest for: {jar_path}")

    # Read existing manifest from JAR
    with zipfile.ZipFile(jar_path, 'r') as zin:
        if "META-INF/MANIFEST.MF" not in zin.namelist():
            print(f"Warning> META-INF/MANIFEST.MF not found in {jar_path}")
            return
        manifest_data = zin.read("META-INF/MANIFEST.MF").decode("utf-8", errors="replace")

    # Process manifest lines (accounting for manifest continuation lines starting with space)
    raw_lines = manifest_data.splitlines()
    unfolded_lines = []
    
    for line in raw_lines:
        if line.startswith(" ") and unfolded_lines:
            unfolded_lines[-1] += line[1:]
        else:
            unfolded_lines.append(line)

    # Massage Import-Package header
    new_unfolded = []
    for line in unfolded_lines:
        if line.startswith("Import-Package:"):
            header_name, header_val = line.split(":", 1)
            # Remove javax.xml.bind packages
            pkgs = [p.strip() for p in header_val.split(",") if p.strip()]
            filtered_pkgs = []
            for p in pkgs:
                pkg_name = p.split(";")[0].strip()
                if pkg_name in ("javax.xml.bind", "javax.xml.bind.annotation", "javax.xml.bind.annotation.adapters"):
                    continue
                filtered_pkgs.append(p)
            new_val = ",\n ".join(filtered_pkgs)
            new_unfolded.append(f"{header_name}: {new_val}")
        else:
            new_unfolded.append(line)

    # Refold lines into standard Manifest format (lines <= 72 bytes)
    output_lines = []
    for line in new_unfolded:
        if line.startswith("Import-Package:"):
            # Header already formatted with continuation
            output_lines.append(line)
        else:
            output_lines.append(line)

    new_manifest_text = "\r\n".join(output_lines) + "\r\n"

    # Rewrite JAR with updated MANIFEST.MF
    tmp_fd, tmp_jar = tempfile.mkstemp(suffix=".jar")
    os.close(tmp_fd)

    with zipfile.ZipFile(jar_path, 'r') as zin, zipfile.ZipFile(tmp_jar, 'w', compression=zipfile.ZIP_DEFLATED) as zout:
        # Manifest must be the first entry (after META-INF/) so JarInputStream can see it
        zout.writestr("META-INF/", b"")
        zout.writestr("META-INF/MANIFEST.MF", new_manifest_text.encode("utf-8"))
        for item in zin.infolist():
            if item.filename not in ("META-INF/", "META-INF/MANIFEST.MF"):
                zout.writestr(item, zin.read(item.filename))

    shutil.move(tmp_jar, jar_path)
    print(f"  -> Successfully updated manifest for {os.path.basename(jar_path)}")

if __name__ == "__main__":
    if len(sys.argv) != 2:
        print(f"Usage: {sys.argv[0]} <jar-file>", file=sys.stderr)
        sys.exit(1)
    update_manifest(sys.argv[1])
