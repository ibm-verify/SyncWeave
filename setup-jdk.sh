#!/bin/bash
# Downloads IBM Semeru JDKs needed for building
set -e

VERSION=21.0.13.10
BASE_URL=https://github.com/ibmruntimes/semeru21-binaries/releases/download/jdk-${VERSION}

mkdir -p adks/ibm/jdk adks/ibm/jre
jdk_x64_linux=ibm-semeru-open-jdk_x64_linux_${VERSION}.tar.gz

echo "Downloading JDK 21..."
cd adks/ibm/jdk
wget ${BASE_URL}/${jdk_x64_linux}
tar -xf ${jdk_x64_linux}
rm -rf ${jdk_x64_linux}
cd -

echo "Done. JDK is ready."

echo "Downloading JREs..."
cd adks/ibm/jre
wget ${BASE_URL}/ibm-semeru-open-jre_x64_linux_${VERSION}.tar.gz

wget ${BASE_URL}/ibm-semeru-open-jre_x64_windows_${VERSION}.zip

wget ${BASE_URL}/ibm-semeru-open-jre_s390x_linux_${VERSION}.tar.gz

wget ${BASE_URL}/ibm-semeru-open-jre_ppc64_aix_${VERSION}.tar.gz

wget ${BASE_URL}/ibm-semeru-open-jre_aarch64_mac_${VERSION}.tar.gz

wget ${BASE_URL}/ibm-semeru-open-jre_x64_mac_${VERSION}.tar.gz

echo "Done. JREs are ready."
cd -
