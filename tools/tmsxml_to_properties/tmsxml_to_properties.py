#!/usr/bin/env python3
#
# Copyright contributors to the SyncWeave project
#
# SPDX-License-Identifier: Apache-2.0
#
"""
Converts a TMSXML message file into a Java properties file.

Python port of tmsxml_to_properties.cpp, for builds where that Linux binary
cannot run (native Windows). It uses lxml, which wraps the same libxml2 /
libxslt / libexslt libraries as the C++ tool, so the transform and its
output are the same.

Usage: tmsxml_to_properties.py <xml-file> <xsl-file> <out-file>

Needs lxml ("pip install lxml"; launchSandbox.ps1 provides it in the sandbox).
"""

import sys


def process_apos(line):
    """Put two apostrophes around every '{n}' parameter, as the C++ tool does.

    The stylesheet would do this through a TMSXML Java extension class that
    libxslt cannot call, so it is done here instead. This is a direct port of
    processApos() in tmsxml_to_properties.cpp, keeping its exact behaviour.
    """
    last_idx = 0
    while True:
        idx = line.find('{', last_idx)
        if idx < 0:
            break

        # Prior character is a "'" but not part of "''" (or '{' starts the line).
        if idx == 0 or (line[idx - 1] == "'" and (idx == 1 or line[idx - 2] != "'")):
            line = line[:idx] + "'" + line[idx:]
            idx += 1

            # Find the closing '}' and make sure two apostrophes follow it.
            end_idx = line.find('}', idx)
            if end_idx >= 0:
                if line[end_idx + 1:] != "''":
                    if end_idx == len(line) - 1 or line[end_idx + 1] != "'":
                        line = line[:end_idx + 1] + "''" + line[end_idx + 1:]
                    else:
                        line = line[:end_idx + 1] + "'" + line[end_idx + 1:]

            # Move past the closing '}'. With no '}', the C++ code's int -1
            # makes this 0, so do the same.
            idx = end_idx + 1

        last_idx = idx + 1

    return line


def main(argv):
    if len(argv) != 4:
        print("Usage: %s [xml-file] [xsl-file] [out-file]" % argv[0])
        return 1

    try:
        from lxml import etree
    except ImportError:
        sys.stderr.write("lxml is not available to %s; install it with: pip install lxml\n"
                         % sys.executable)
        return 1

    xml_file, xsl_file, out_file = argv[1], argv[2], argv[3]

    try:
        xsl = etree.XSLT(etree.parse(xsl_file))
    except (etree.XMLSyntaxError, etree.XSLTParseError, OSError) as e:
        sys.stderr.write("XSL file [%s] not loaded: %s\n" % (xsl_file, e))
        return 1

    try:
        doc = etree.parse(xml_file)
    except (etree.XMLSyntaxError, OSError) as e:
        sys.stderr.write("XML file [%s] not loaded: %s\n" % (xml_file, e))
        return 1

    # Same parameters as the C++ tool. Like libxslt's C API, lxml takes them
    # as XPath expressions, not strings, so pass them unquoted to match it.
    try:
        res = xsl(doc, preformat="TRUE", doubleapos="TRUE", varonly="TRUE")
    except etree.XSLTApplyError as e:
        sys.stderr.write("Error translating file [%s]: %s\n" % (xml_file, e))
        return 1

    # bytes() serialises with the stylesheet's xsl:output (method text, UTF-8),
    # as xsltSaveResultToString does. A result with no output gives b"".
    raw = bytes(res)
    if not raw:
        # The C++ tool writes an empty file in this case.
        text_lines = []
    else:
        text_lines = raw.decode('utf-8').split('\n')

    try:
        # newline='\n': the C++ tool writes '\n' line endings (std::endl).
        with open(out_file, 'w', encoding='utf-8', newline='\n') as out:
            for line in text_lines:
                out.write(process_apos(line))
                out.write('\n')
    except OSError as e:
        sys.stderr.write("Failed to open the output file: %s (%s)\n" % (out_file, e))
        return 1

    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv))
