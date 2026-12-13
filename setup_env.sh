#!/usr/bin/env bash
#
# Copyright contributors to the SyncWeave project
#
# SPDX-License-Identifier: Apache-2.0
#
# =========================================================================
#  SyncWeave Build Environment Initializer (Linux / macOS / POSIX)
#  Usage: source setup_env.sh
# =========================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export SYNC_HOME="${SCRIPT_DIR}"
export TOOLS_HOME="${SYNC_HOME}/tools"

echo "=========================================================="
echo "  SyncWeave Build Environment Setup (Linux / macOS)"
echo "=========================================================="

# 1. Discover / Validate JAVA_HOME
if [ -z "${JAVA_HOME:-}" ] || [ ! -f "${JAVA_HOME}/bin/javac" ]; then
    # Look for local JDK in adks or system paths
    for candidate in \
        "${SYNC_HOME}/adks/ibm/jdk"/jdk-21* \
        "${SYNC_HOME}/adks/ibm/jdk"/jdk-11* \
        /usr/lib/jvm/java-21* \
        /usr/lib/jvm/java-17* \
        /usr/lib/jvm/java-11* \
        /Library/Java/JavaVirtualMachines/temurin-21.jdk/Contents/Home \
        /Library/Java/JavaVirtualMachines/semeru-21.jdk/Contents/Home; do
        if [ -f "${candidate}/bin/javac" ]; then
            export JAVA_HOME="${candidate}"
            break
        fi
    done
fi

if [ -n "${JAVA_HOME:-}" ] && [ -f "${JAVA_HOME}/bin/javac" ]; then
    export PATH="${JAVA_HOME}/bin:${PATH}"
    echo "[OK] JAVA_HOME : ${JAVA_HOME}"
else
    echo "[WARN] JAVA_HOME is not set to a valid JDK."
fi

# 2. Discover / Validate ANT_HOME
if [ -z "${ANT_HOME:-}" ] || [ ! -f "${ANT_HOME}/bin/ant" ]; then
    for candidate in \
        "${SYNC_HOME}/ant"/apache-ant-* \
        /usr/local/opt/ant \
        /opt/homebrew/opt/ant; do
        if [ -f "${candidate}/bin/ant" ]; then
            export ANT_HOME="${candidate}"
            break
        fi
    done
fi

if [ -n "${ANT_HOME:-}" ] && [ -f "${ANT_HOME}/bin/ant" ]; then
    export PATH="${ANT_HOME}/bin:${PATH}"
    echo "[OK] ANT_HOME  : ${ANT_HOME}"
elif command -v ant >/dev/null 2>&1; then
    echo "[OK] Ant found in PATH: $(command -v ant)"
else
    echo "[WARN] Apache Ant not found in ANT_HOME or PATH."
fi

# 3. Check Python 3
if command -v python3 >/dev/null 2>&1; then
    echo "[OK] Python 3  : $(command -v python3) ($(python3 --version))"
elif command -v python >/dev/null 2>&1; then
    echo "[OK] Python    : $(command -v python) ($(python --version))"
else
    echo "[WARN] Python 3 not found in PATH."
fi

echo "=========================================================="
echo "Environment configured. Run 'ant -f build.xml' to build."
echo "=========================================================="
