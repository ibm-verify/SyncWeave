#!/usr/bin/env python3
#
# Copyright contributors to the SyncWeave project
#
# SPDX-License-Identifier: Apache-2.0
#
"""
fix_osgi_bundles.py - Cross-platform replacement for fix_osgi_bundles.sh

Fixes OSGi manifests for third-party JARs that don't have proper OSGi bundle metadata.
Required for Java 17/21 migration.
"""

import sys
import os
import zipfile
import tempfile
import shutil

def replace_manifest(jar_path, manifest_content, dest_jar_path=None):
    if not os.path.isfile(jar_path):
        print(f"Warning> {os.path.basename(jar_path)} not found, skipping")
        return False

    tmp_fd, tmp_jar = tempfile.mkstemp(suffix=".jar")
    os.close(tmp_fd)

    with zipfile.ZipFile(jar_path, 'r') as zin, zipfile.ZipFile(tmp_jar, 'w', compression=zipfile.ZIP_DEFLATED) as zout:
        # Manifest must be the first entry (after META-INF/) so JarInputStream can see it
        zout.writestr("META-INF/", b"")
        zout.writestr("META-INF/MANIFEST.MF", manifest_content.strip().encode("utf-8") + b"\r\n\r\n")
        for item in zin.infolist():
            if item.filename not in ("META-INF/", "META-INF/MANIFEST.MF"):
                zout.writestr(item, zin.read(item.filename))

    target = dest_jar_path if dest_jar_path else jar_path
    if dest_jar_path and dest_jar_path != jar_path and os.path.isfile(jar_path):
        os.remove(jar_path)
    shutil.move(tmp_jar, target)
    return True

def fix_javax_inject(libdir):
    jar = os.path.join(libdir, "javax.inject.jar")
    dest_jar = os.path.join(libdir, "javax.inject_1.0.0.jar")
    # If already renamed, we might check dest_jar as well
    src = jar if os.path.isfile(jar) else dest_jar
    manifest = """Manifest-Version: 1.0
Bundle-ManifestVersion: 2
Bundle-Name: javax.inject
Bundle-SymbolicName: javax.inject
Bundle-Version: 1.0.0
Bundle-Vendor: JSR-330
Export-Package: javax.inject;version="1.0.0"
Bundle-RequiredExecutionEnvironment: JavaSE-1.8
"""
    if replace_manifest(src, manifest, dest_jar):
        print("  -> Created javax.inject_1.0.0.jar with proper OSGi manifest")

def fix_slf4j_api(libdir):
    jar = os.path.join(libdir, "slf4j.api_2.0.3.jar")
    manifest = """Manifest-Version: 1.0
Bundle-SymbolicName: slf4j.api
Bundle-Name: SLF4J API
Bundle-Version: 2.0.3
Bundle-ManifestVersion: 2
Bundle-Vendor: QOS.ch
Export-Package: org.slf4j;version="2.0.3",
 org.slf4j.spi;version="2.0.3",
 org.slf4j.helpers;version="2.0.3",
 org.slf4j.event;version="2.0.3"
Bundle-RequiredExecutionEnvironment: JavaSE-1.8
"""
    if replace_manifest(jar, manifest):
        print("  -> Fixed slf4j.api_2.0.3 manifest")

def fix_slf4j_jdk(libdir):
    jar = os.path.join(libdir, "slf4j.jdk14_1.7.36.jar")
    manifest = """Manifest-Version: 1.0
Bundle-ManifestVersion: 2
Bundle-Name: SLF4J JDK14 Binding
Bundle-SymbolicName: slf4j.jdk14
Bundle-Version: 1.7.36
Bundle-Vendor: QOS.ch
Import-Package: org.slf4j;version="[1.7.0,3.0.0)",
 org.slf4j.spi;version="[1.7.0,3.0.0)",
 org.slf4j.helpers;version="[1.7.0,3.0.0)"
Export-Package: org.slf4j.impl;version="1.7.36"
Bundle-RequiredExecutionEnvironment: JavaSE-1.8
Fragment-Host: slf4j.api
"""
    if replace_manifest(jar, manifest):
        print("  -> Fixed slf4j.jdk14_1.7.36 manifest")

def fix_javax_xml_bind(libdir):
    jar = os.path.join(libdir, "javax.xml.bind_2.3.1.jar")
    manifest = """Manifest-Version: 1.0
Bundle-ManifestVersion: 2
Bundle-Name: JAXB API
Bundle-SymbolicName: javax.xml.bind
Bundle-Version: 2.3.1
Bundle-Vendor: Oracle
Export-Package: javax.xml.bind;version="2.3.1",
 javax.xml.bind.annotation;version="2.3.1",
 javax.xml.bind.annotation.adapters;version="2.3.1",
 javax.xml.bind.attachment;version="2.3.1",
 javax.xml.bind.helpers;version="2.3.1",
 javax.xml.bind.util;version="2.3.1"
Import-Package: javax.activation;resolution:=optional,
 javax.xml.namespace,
 javax.xml.stream,
 javax.xml.transform,
 javax.xml.transform.stream,
 org.w3c.dom
Bundle-RequiredExecutionEnvironment: JavaSE-1.8
"""
    if replace_manifest(jar, manifest):
        print("  -> Fixed javax.xml.bind_2.3.1 manifest")

def fix_org_ow2_asm(libdir):
    jar = os.path.join(libdir, "org.ow2.asm_9.6.0.jar")
    manifest = """Manifest-Version: 1.0
Bundle-ManifestVersion: 2
Bundle-Name: ASM Core
Bundle-SymbolicName: org.ow2.asm
Bundle-Version: 9.6.0
Bundle-Vendor: OW2
Export-Package: org.objectweb.asm;version="9.6.0",
 org.objectweb.asm.signature;version="9.6.0"
Bundle-RequiredExecutionEnvironment: JavaSE-1.8
"""
    if replace_manifest(jar, manifest):
        print("  -> Fixed org.ow2.asm_9.6.0 manifest")

def fix_org_ow2_asm_commons(libdir):
    jar = os.path.join(libdir, "org.ow2.asm.commons_9.6.0.jar")
    manifest = """Manifest-Version: 1.0
Bundle-SymbolicName: org.ow2.asm.commons
Export-Package: org.objectweb.asm.commons;version="9.6.0"
Bundle-Name: ASM Commons
Bundle-Version: 9.6.0
Bundle-ManifestVersion: 2
Bundle-RequiredExecutionEnvironment: JavaSE-1.8
Bundle-Vendor: OW2
Import-Package: org.objectweb.asm;version="[9.6,10)",
 org.objectweb.asm.signature;version="[9.6,10)",
 org.objectweb.asm.tree;version="[9.6,10)"
"""
    if replace_manifest(jar, manifest):
        print("  -> Fixed org.ow2.asm.commons_9.6.0 manifest")

def fix_org_ow2_asm_tree(libdir):
    jar = os.path.join(libdir, "org.ow2.asm.tree_9.6.0.jar")
    manifest = """Manifest-Version: 1.0
Bundle-SymbolicName: org.ow2.asm.tree
Export-Package: org.objectweb.asm.tree;version="9.6.0",
 org.objectweb.asm.tree.analysis;version="9.6.0"
Bundle-Name: ASM Tree
Bundle-Version: 9.6.0
Bundle-ManifestVersion: 2
Bundle-RequiredExecutionEnvironment: JavaSE-1.8
Bundle-Vendor: OW2
Import-Package: org.objectweb.asm;version="[9.6,10)"
"""
    if replace_manifest(jar, manifest):
        print("  -> Fixed org.ow2.asm.tree_9.6.0 manifest")

def fix_org_ow2_asm_util(libdir):
    jar = os.path.join(libdir, "org.ow2.asm.util_9.6.0.jar")
    manifest = """Manifest-Version: 1.0
Bundle-SymbolicName: org.ow2.asm.util
Export-Package: org.objectweb.asm.util;version="9.6.0"
Bundle-Name: ASM Util
Bundle-Version: 9.6.0
Bundle-ManifestVersion: 2
Bundle-RequiredExecutionEnvironment: JavaSE-1.8
Bundle-Vendor: OW2
Import-Package: org.objectweb.asm;version="[9.6,10)",
 org.objectweb.asm.signature;version="[9.6,10)",
 org.objectweb.asm.tree;version="[9.6,10)",
 org.objectweb.asm.tree.analysis;version="[9.6,10)"
"""
    if replace_manifest(jar, manifest):
        print("  -> Fixed org.ow2.asm.util_9.6.0 manifest")

def fix_org_ow2_asm_analysis(libdir):
    jar = os.path.join(libdir, "org.ow2.asm.analysis_9.6.0.jar")
    manifest = """Manifest-Version: 1.0
Bundle-SymbolicName: org.ow2.asm.analysis
Export-Package: org.objectweb.asm.tree.analysis;version="9.6.0"
Bundle-Name: ASM Analysis
Bundle-Version: 9.6.0
Bundle-ManifestVersion: 2
Bundle-RequiredExecutionEnvironment: JavaSE-1.8
Bundle-Vendor: OW2
Import-Package: org.objectweb.asm;version="[9.6,10)",
 org.objectweb.asm.tree;version="[9.6,10)",
 org.objectweb.asm.tree.analysis;version="[9.6,10)"
"""
    if replace_manifest(jar, manifest):
        print("  -> Fixed org.ow2.asm.analysis_9.6.0 manifest")

def main():
    if len(sys.argv) != 2:
        print(f"Usage: {sys.argv[0]} <lib_directory>", file=sys.stderr)
        sys.exit(1)

    libdir = sys.argv[1]
    if not os.path.isdir(libdir):
        print(f"Error> {libdir} does not exist!", file=sys.stderr)
        sys.exit(1)

    print(f"Fixing OSGi bundles in: {libdir}\n")

    fix_javax_inject(libdir)
    fix_slf4j_api(libdir)
    fix_slf4j_jdk(libdir)
    fix_javax_xml_bind(libdir)
    fix_org_ow2_asm(libdir)
    fix_org_ow2_asm_commons(libdir)
    fix_org_ow2_asm_tree(libdir)
    fix_org_ow2_asm_util(libdir)
    fix_org_ow2_asm_analysis(libdir)

    print("\nOSGi bundle fixes completed successfully")

if __name__ == "__main__":
    main()
