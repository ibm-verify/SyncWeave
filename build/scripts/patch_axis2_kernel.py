#!/usr/bin/env python3
#
# Copyright contributors to the SyncWeave project
#
# SPDX-License-Identifier: Apache-2.0
#
"""
patch_axis2_kernel.py - Cross-platform replacement for patch_axis2_kernel.sh

Removes the LocalTransportSender <transportSender> entry from both
axis2.xml and org/apache/axis2/deployment/axis2_default.xml embedded inside axis2-kernel.jar.
"""

import sys
import os
import zipfile
import tempfile
import shutil
import re

def patch_axis2_xml(xml_content):
    # Remove self-closing transportSender for local transport
    patched = re.sub(
        r'\s*<transportSender[^>]*class="org\.apache\.axis2\.transport\.local\.LocalTransportSender"[^/]*/>\s*\n?',
        '\n',
        xml_content
    )
    # Remove multi-line transportSender block for local transport
    patched = re.sub(
        r'\s*<transportSender[^>]*class="org\.apache\.axis2\.transport\.local\.LocalTransportSender"[^>]*>.*?</transportSender>\s*\n?',
        '\n',
        patched,
        flags=re.DOTALL
    )
    return patched

def patch_jar(jar_path):
    if not os.path.isfile(jar_path):
        print(f"Error> {jar_path} does not exist!", file=sys.stderr)
        sys.exit(1)

    xml_targets = ["axis2.xml", "org/apache/axis2/deployment/axis2_default.xml"]
    
    tmp_fd, tmp_jar = tempfile.mkstemp(suffix=".jar")
    os.close(tmp_fd)

    patched_count = 0
    with zipfile.ZipFile(jar_path, 'r') as zin, zipfile.ZipFile(tmp_jar, 'w', compression=zipfile.ZIP_DEFLATED) as zout:
        for item in zin.infolist():
            content = zin.read(item.filename)
            if item.filename in xml_targets:
                text = content.decode("utf-8", errors="replace")
                if "LocalTransportSender" in text:
                    new_text = patch_axis2_xml(text)
                    zout.writestr(item, new_text.encode("utf-8"))
                    patched_count += 1
                    print(f"  -> Patched {item.filename}")
                else:
                    zout.writestr(item, content)
            else:
                zout.writestr(item, content)

    if patched_count > 0:
        shutil.move(tmp_jar, jar_path)
        print("axis2-kernel.jar patched successfully: LocalTransportSender removed.")
    else:
        if os.path.exists(tmp_jar):
            os.remove(tmp_jar)
        print("axis2-kernel.jar: LocalTransportSender not found — no patch needed.")

if __name__ == "__main__":
    if len(sys.argv) != 2:
        print(f"Usage: {sys.argv[0]} <path-to-axis2-kernel.jar>", file=sys.stderr)
        sys.exit(1)
    patch_jar(sys.argv[1])
