#!/usr/bin/env python3
#
# Copyright contributors to the SyncWeave project
#
# SPDX-License-Identifier: Apache-2.0
#
"""
patch_osgi_ee_profiles.py - Cross-platform replacement for patch_osgi_ee_profiles.sh

Patches org.eclipse.osgi_*.jar to add JavaSE EE profile descriptors for
Java 10 through 25 if not already present.
"""

import sys
import os
import glob
import zipfile
import tempfile
import shutil

SYSTEM_PACKAGES_TEMPLATE = """org.osgi.framework.system.packages = \\
 java.applet,\\
 java.awt,\\
 java.awt.color,\\
 java.awt.datatransfer,\\
 java.awt.desktop,\\
 java.awt.dnd,\\
 java.awt.event,\\
 java.awt.font,\\
 java.awt.geom,\\
 java.awt.im,\\
 java.awt.im.spi,\\
 java.awt.image,\\
 java.awt.image.renderable,\\
 java.awt.print,\\
 java.beans,\\
 java.beans.beancontext,\\
 java.io,\\
 java.lang,\\
 java.lang.annotation,\\
 java.lang.instrument,\\
 java.lang.invoke,\\
 java.lang.management,\\
 java.lang.module,\\
 java.lang.ref,\\
 java.lang.reflect,\\
 java.math,\\
 java.net,\\
 java.net.spi,\\
 java.nio,\\
 java.nio.channels,\\
 java.nio.channels.spi,\\
 java.nio.charset,\\
 java.nio.charset.spi,\\
 java.nio.file,\\
 java.nio.file.attribute,\\
 java.nio.file.spi,\\
 java.rmi,\\
 java.rmi.dgc,\\
 java.rmi.registry,\\
 java.rmi.server,\\
 java.security,\\
 java.security.cert,\\
 java.security.interfaces,\\
 java.security.spec,\\
 java.sql,\\
 java.text,\\
 java.text.spi,\\
 java.time,\\
 java.time.chrono,\\
 java.time.format,\\
 java.time.temporal,\\
 java.time.zone,\\
 java.util,\\
 java.util.concurrent,\\
 java.util.concurrent.atomic,\\
 java.util.concurrent.locks,\\
 java.util.function,\\
 java.util.jar,\\
 java.util.logging,\\
 java.util.prefs,\\
 java.util.regex,\\
 java.util.spi,\\
 java.util.stream,\\
 java.util.zip,\\
 javax.accessibility,\\
 javax.annotation,\\
 javax.annotation.processing,\\
 javax.crypto,\\
 javax.crypto.interfaces,\\
 javax.crypto.spec,\\
 javax.imageio,\\
 javax.imageio.event,\\
 javax.imageio.metadata,\\
 javax.imageio.plugins.bmp,\\
 javax.imageio.plugins.jpeg,\\
 javax.imageio.spi,\\
 javax.imageio.stream,\\
 javax.lang.model,\\
 javax.lang.model.element,\\
 javax.lang.model.type,\\
 javax.lang.model.util,\\
 javax.management,\\
 javax.management.loading,\\
 javax.management.modelmbean,\\
 javax.management.monitor,\\
 javax.management.openmbean,\\
 javax.management.relation,\\
 javax.management.remote,\\
 javax.management.remote.rmi,\\
 javax.management.timer,\\
 javax.naming,\\
 javax.naming.directory,\\
 javax.naming.event,\\
 javax.naming.ldap,\\
 javax.naming.spi,\\
 javax.net,\\
 javax.net.ssl,\\
 javax.print,\\
 javax.print.attribute,\\
 javax.print.attribute.standard,\\
 javax.print.event,\\
 javax.rmi.ssl,\\
 javax.script,\\
 javax.security.auth,\\
 javax.security.auth.callback,\\
 javax.security.auth.kerberos,\\
 javax.security.auth.login,\\
 javax.security.auth.spi,\\
 javax.security.auth.x500,\\
 javax.security.cert,\\
 javax.security.sasl,\\
 javax.sound.midi,\\
 javax.sound.midi.spi,\\
 javax.sound.sampled,\\
 javax.sound.sampled.spi,\\
 javax.sql,\\
 javax.sql.rowset,\\
 javax.sql.rowset.serial,\\
 javax.sql.rowset.spi,\\
 javax.swing,\\
 javax.swing.border,\\
 javax.swing.colorchooser,\\
 javax.swing.event,\\
 javax.swing.filechooser,\\
 javax.swing.plaf,\\
 javax.swing.plaf.basic,\\
 javax.swing.plaf.metal,\\
 javax.swing.plaf.multi,\\
 javax.swing.plaf.nimbus,\\
 javax.swing.plaf.synth,\\
 javax.swing.table,\\
 javax.swing.text,\\
 javax.swing.text.html,\\
 javax.swing.text.html.parser,\\
 javax.swing.text.rtf,\\
 javax.swing.tree,\\
 javax.swing.undo,\\
 javax.tools,\\
 javax.xml,\\
 javax.xml.catalog,\\
 javax.xml.crypto,\\
 javax.xml.crypto.dom,\\
 javax.xml.crypto.dsig,\\
 javax.xml.crypto.dsig.dom,\\
 javax.xml.crypto.dsig.keyinfo,\\
 javax.xml.crypto.dsig.spec,\\
 javax.xml.datatype,\\
 javax.xml.namespace,\\
 javax.xml.parsers,\\
 javax.xml.stream,\\
 javax.xml.stream.events,\\
 javax.xml.stream.util,\\
 javax.xml.transform,\\
 javax.xml.transform.dom,\\
 javax.xml.transform.sax,\\
 javax.xml.transform.stax,\\
 javax.xml.transform.stream,\\
 javax.xml.validation,\\
 javax.xml.xpath,\\
 org.ietf.jgss,\\
 org.w3c.dom,\\
 org.w3c.dom.bootstrap,\\
 org.w3c.dom.css,\\
 org.w3c.dom.events,\\
 org.w3c.dom.html,\\
 org.w3c.dom.ls,\\
 org.w3c.dom.ranges,\\
 org.w3c.dom.stylesheets,\\
 org.w3c.dom.traversal,\\
 org.w3c.dom.views,\\
 org.w3c.dom.xpath,\\
 org.xml.sax,\\
 org.xml.sax.ext,\\
 org.xml.sax.helpers
org.osgi.framework.bootdelegation = \\
 javax.*,\\
 org.ietf.jgss,\\
 org.w3c.*,\\
 org.xml.*,\\
 sun.*,\\
 com.sun.*
"""

def generate_profile(ver):
    ee_list = (
        " OSGi/Minimum-1.0,\\\n"
        " OSGi/Minimum-1.1,\\\n"
        " OSGi/Minimum-1.2,\\\n"
        " JavaSE/compact1-1.8,\\\n"
        " JavaSE/compact2-1.8,\\\n"
        " JavaSE/compact3-1.8,\\\n"
        " JRE-1.1,\\\n"
        " J2SE-1.2,\\\n"
        " J2SE-1.3,\\\n"
        " J2SE-1.4,\\\n"
        " J2SE-1.5,\\\n"
        " JavaSE-1.6,\\\n"
        " JavaSE-1.7,\\\n"
        " JavaSE-1.8,\\\n"
        " JavaSE-9"
    )
    cap_versions = "1.0, 1.1, 1.2, 1.3, 1.4, 1.5, 1.6, 1.7, 1.8, 9.0"
    for v in range(10, ver + 1):
        ee_list += f",\\\n JavaSE-{v}"
        cap_versions += f", {v}.0"

    content = f"""###############################################################################
# Auto-generated by patch_osgi_ee_profiles.py for Java {ver} support.
###############################################################################

{SYSTEM_PACKAGES_TEMPLATE}
org.osgi.framework.executionenvironment = \\
{ee_list}
org.osgi.framework.system.capabilities = \\
 osgi.ee; osgi.ee="OSGi/Minimum"; version:List<Version>="1.0, 1.1, 1.2",\\
 osgi.ee; osgi.ee="JRE"; version:List<Version>="1.0, 1.1",\\
 osgi.ee; osgi.ee="JavaSE"; version:List<Version>="1.0, 1.1, 1.2, 1.3, 1.4, 1.5, 1.6, 1.7, 1.8, 9.0, {cap_versions}",\\
 osgi.ee; osgi.ee="JavaSE/compact1"; version:List<Version>="1.8, 9.0",\\
 osgi.ee; osgi.ee="JavaSE/compact2"; version:List<Version>="1.8, 9.0",\\
 osgi.ee; osgi.ee="JavaSE/compact3"; version:List<Version>="1.8, 9.0"
osgi.java.profile.name = JavaSE-{ver}
org.eclipse.jdt.core.compiler.compliance={ver}
org.eclipse.jdt.core.compiler.source={ver}
org.eclipse.jdt.core.compiler.codegen.inlineJsrBytecode=enabled
org.eclipse.jdt.core.compiler.codegen.targetPlatform={ver}
org.eclipse.jdt.core.compiler.problem.assertIdentifier=error
org.eclipse.jdt.core.compiler.problem.enumIdentifier=error
"""
    return content

def patch_plugins_dir(plugins_dir):
    matches = glob.glob(os.path.join(plugins_dir, "org.eclipse.osgi_*.jar"))
    if not matches:
        print(f"ERROR: Could not find org.eclipse.osgi_*.jar in {plugins_dir}", file=sys.stderr)
        sys.exit(1)

    osgi_jar = matches[0]

    with zipfile.ZipFile(osgi_jar, 'r') as zin:
        namelist = zin.namelist()
        if "JavaSE-11.profile" in namelist:
            print("org.eclipse.osgi already patched with JavaSE-11+ profiles, skipping.")
            return

    print(f"Patching {osgi_jar} with JavaSE-10 through JavaSE-25 profiles...")

    # Build new profile.list
    profile_list_lines = [
        "###############################################################################",
        "# Patched by patch_osgi_ee_profiles.py to add JavaSE-10 through JavaSE-25.",
        "###############################################################################",
        "java.profiles = \\"
    ]
    for ver in range(25, 9, -1):
        profile_list_lines.append(f" JavaSE-{ver}.profile,\\")

    tail_profiles = [
        " JavaSE-9.profile,\\",
        " JavaSE-1.8.profile,\\",
        " JavaSE-1.7.profile,\\",
        " JavaSE-1.6.profile,\\",
        " J2SE-1.5.profile,\\",
        " J2SE-1.4.profile,\\",
        " J2SE-1.3.profile,\\",
        " J2SE-1.2.profile,\\",
        " JRE-1.1.profile,\\",
        " JavaSE_compact1-1.8.profile,\\",
        " JavaSE_compact2-1.8.profile,\\",
        " JavaSE_compact3-1.8.profile,\\",
        " CDC-1.1_Foundation-1.1.profile,\\",
        " CDC-1.0_Foundation-1.0.profile,\\",
        " OSGi_Minimum-1.0.profile,\\",
        " OSGi_Minimum-1.1.profile,\\",
        " OSGi_Minimum-1.2.profile"
    ]
    profile_list_lines.extend(tail_profiles)
    new_profile_list = "\n".join(profile_list_lines) + "\n"

    # Generate all profile contents
    new_files = {"profile.list": new_profile_list.encode("utf-8")}
    for ver in range(10, 26):
        new_files[f"JavaSE-{ver}.profile"] = generate_profile(ver).encode("utf-8")

    tmp_fd, tmp_jar = tempfile.mkstemp(suffix=".jar")
    os.close(tmp_fd)

    with zipfile.ZipFile(osgi_jar, 'r') as zin, zipfile.ZipFile(tmp_jar, 'w', compression=zipfile.ZIP_DEFLATED) as zout:
        for item in zin.infolist():
            if item.filename not in new_files:
                zout.writestr(item, zin.read(item.filename))
        for filename, data in new_files.items():
            zout.writestr(filename, data)

    shutil.move(tmp_jar, osgi_jar)
    print(f"Successfully patched {osgi_jar} with JavaSE-10 through JavaSE-25 profiles.")

if __name__ == "__main__":
    if len(sys.argv) < 2:
        print(f"Usage: {sys.argv[0]} <eclipse-plugins-dir>", file=sys.stderr)
        sys.exit(1)
    patch_plugins_dir(sys.argv[1])
