#!/bin/sh

#
# Copyright contributors to the SyncWeave project
set -eu
# 'pipefail' is not available in every sh (for example dash), so it is only
# switched on when this shell supports it.
if (set -o pipefail) 2>/dev/null ; then
    set -o pipefail
fi
src=`dirname $0`
#set -vx

#############################################################################
# Display a message

Echo() {
    name=$1; shift

    # Work out the name of the catalog file which is to be used.
    cat_lang=en

    case "${LANG:-}" in
        *de*) cat_lang=de ;;
        *es*) cat_lang=es ;;
        *fr*) cat_lang=fr ;;
        *it*) cat_lang=it ;;
        *ja*) cat_lang=ja ;;
        *ko*) cat_lang=ko ;;
        *pt_BR*) cat_lang=pt_BR ;;
        *zh_CN*) cat_lang=zh_CN ;;
        *zh_TW*) cat_lang=zh_TW ;;
    esac

    cat_file=$src/NLS/install_$cat_lang.json

    if [ ! -f "$cat_file" ] ; then
        echo "Error> the catalog file, $cat_file, is missing!"
        exit 1
    fi

    msg=`grep \"$name\" $cat_file | cut -f 4 -d '"'`

    if [ -z "$msg" ] ; then
        echo "Error> an unknown message was specified: $name!"
        exit 1
    fi

    printf "$msg" $*
    printf "\n"
}

#############################################################################
# Main line.
# Version of the release being applied, taken from the build.properties shipped in this package.
CURRENT_VERSION=`grep version $src/build.properties | cut -f 2 -d '='`
if [ $# -ne 1 ] ; then
    echo "Usage: $0 <product install folder>"
    exit 1
fi
dst=$1
BASE_ARCHIVE=""
ECLIPSECE_ARCHIVE=""

if [ ! -f $dst/etc/build.properties ] ; then
    echo "Error - Invalid product install folder. Enter valid product install location."
    exit 1
fi
	version=`grep version $dst/etc/build.properties | cut -f 2 -d '='`
    PREV_VERSION=$version
	echo "Installed version: $version, package version: $CURRENT_VERSION"
	if [ "$CURRENT_VERSION" \> "$version" ]; then
		#echo $CURRENT_VERSION " is lexicographically greater then $version"
		echo "Please wait... upgrade will start."
	elif [ "$CURRENT_VERSION" \< "$version" ]; then
		#echo $version " is lexicographically greater than $CURRENT_VERSION"
		echo "IVDI " $version " is found installed. Upgraded version is already installed. Exiting install."
		exit 0
	else
		echo "Installation is up to date. Exiting install."
		exit 0
	fi

	set +e
	# Only take the backup once.  If an earlier run failed part way, the
	# install folder is already partly overwritten, and backing it up again
	# would replace the good backup with damaged files.
	if [ -d "$dst/maintenance/BACKUP/$version" ] ; then
		echo "Backup for $version already exists - keeping the existing backup."
	else
		mkdir -p $dst/maintenance/BACKUP/$version
		cp -r $dst/bin $dst/maintenance/BACKUP/$version
		cp -r $dst/etc $dst/maintenance/BACKUP/$version
		if [ -d $dst/jscript ] ; then
			cp -r $dst/jscript $dst/maintenance/BACKUP/$version
		fi
		if [ -d $dst/examples ] ; then
			cp -r $dst/examples $dst/maintenance/BACKUP/$version
		fi
		cp -r $dst/L* $dst/maintenance/BACKUP/$version
		cp -r $dst/l* $dst/maintenance/BACKUP/$version
		cp -r $dst/osgi $dst/maintenance/BACKUP/$version
		cp -r $dst/p* $dst/maintenance/BACKUP/$version
		cp -r $dst/jars/ $dst/maintenance/BACKUP/$version
		cp -r $dst/t* $dst/maintenance/BACKUP/$version
		cp -r $dst/S* $dst/maintenance/BACKUP/$version
		cp -r $dst/s* $dst/maintenance/BACKUP/$version
		cp -r $dst/x* $dst/maintenance/BACKUP/$version
		cp -r $dst/X* $dst/maintenance/BACKUP/$version
		cp -r $dst/i* $dst/maintenance/BACKUP/$version
	fi

# Check to ensure that this installation is being run on the correct
# platform.  We do this by checking the platform, and ensuring that the
# corresponding eclipse zip file is present.

file_to_check=

case `uname -a` in
    *Darwin*x86_64*)
        #file_to_check=$src/eclipsece-macosx.cocoa.x86_64.tar.gz
        ;;
    *Darwin*arm64*)
        #file_to_check=$src/eclipsece-macosx.cocoa.aarch64.tar.gz
        ;;
    *Linux*x86_64*)
        #file_to_check=$src/eclipsece-linux.gtk.x86_64.tar.gz
        ;;
    *Linux*s390x*)
        #file_to_check=`ls $src/ibm-semeru-certified-jre_s390x_linux_*.tar.gz 2>/dev/null`
        ;;
    *AIX*)
        #file_to_check=`ls $src/ibm-semeru-certified-jre_ppc64_aix_*.tar.gz 2>/dev/null`
        ;;
esac

#if [ -z "$file_to_check" -o ! -f "$file_to_check" ] ; then
#    Echo bad_platform
#    exit 1
#fi

mkdir -p $dst

# The OSGi bundles are replaced as a set, as in a new install.  Extracting over
# the old osgi/plugins would leave the bundles which the new package no longer
# ships, and these conflict with the new ones (for example javax.servlet cannot
# be found by the Jetty bundle).  The old folder is only moved aside here, and it
# is removed at the end once everything worked.  A copy is also in the backup.
# Equinox keeps its resolved bundle state in osgi/configuration/org.eclipse.osgi;
# it describes the old bundles, so it is removed and Equinox rebuilds it.
rm -rf "$dst/osgi/plugins.old"
if [ -d "$dst/osgi/plugins" ] ; then
    mv "$dst/osgi/plugins" "$dst/osgi/plugins.old"
fi
rm -rf "$dst/osgi/configuration/org.eclipse.osgi"

if [ `uname` = "AIX" ] ; then
    PATH="$PATH:/usr/lib/instl"
fi

dst=`realpath $dst`

# Add the license files.
#cp -R $src/license $dst/

# Extract the TDI zips to the destination directory...
for i in `ls $src/*.zip 2>/dev/null`; do
    extract=0

    if [ `basename $0` = "install_ce.sh" ] ; then
        case `basename $i` in
            TDI_*) extract=1 ;;
            #eclipsece-*) extract=1 ;;
            #ibm-semeru-*) extract=1 ;;
        esac
    else
        case `basename $i` in
            TDI_Base*) extract=1 ;;
            TDI_Server*) extract=1 ;;
            TDI_Plugins*) extract=1 ;;
            TDI_LUM*) extract=1 ;;
            TDI_Examples*) extract=1 ;;
			eclipsece-*) extract=1 ;;
            #ibm-semeru-*) extract=1 ;;
        esac
    fi

    if [ $extract -eq 1 ] ; then
        Echo extracting "`basename $i`"
        unzip -q -o $i -d $dst
    fi
done

# Extract the TDI compressed tar files to the destination directory...
for i in `ls $src/*.tar.gz 2>/dev/null`; do
    extract=0

    if [ `basename $0` = "install_ce.sh" ] ; then
        case `basename $i` in
            TDI_*) extract=1 ;;
            #eclipsece-*) extract=1 ;;
            #ibm-semeru-*) extract=1 ;;
        esac
    else
        case `basename $i` in
            TDI_Base*)
                extract=1
                if [ "`basename $i`" = "TDI_Base.tar.gz" ] ; then
                   BASE_ARCHIVE=`basename $i`
                fi
                ;;
            TDI_Server*) extract=1 ;;
            TDI_Plugins*) extract=1 ;;
            TDI_LUM*) extract=1 ;;
            TDI_Examples*) extract=1 ;;
			eclipsece-*)
                extract=1
                ECLIPSECE_ARCHIVE=`basename $i`
                ;;
            #ibm-semeru-*) extract=1 ;;
        esac
    fi

    if [ $extract -eq 1 ] ; then
        Echo extracting "`basename $i`"
        if [ "`basename $i`" = "${BASE_ARCHIVE}" ] ; then
            gzip -d -c $i | tar -x -f - -C $dst --exclude='etc/build.properties'
        elif [ "`basename $i`" = "${ECLIPSECE_ARCHIVE}" ] ; then
            rm -rf ${dst}/ce/eclipsece/plugins/com.ibm.di.*.jar
            rm -rf ${dst}/ce/eclipsece/plugins/com.ibm.tdi.*.jar
            gzip -d -c $i | tar -x -f - -C $dst/ce
        else
            gzip -d -c $i | tar -x -f - -C $dst
        fi
    fi
done

arch=`uname -m`
case `uname -a` in
*Linux*x86_64*)
    set -e
    Echo extracting TDI_CEUNIX.tar.gz
    gzip -d -c $src/TDI_CEUNIX.tar.gz | tar -x -f - -C $dst
    # The plugins archive is optional - not every build ships it.
    if [ -f $src/TDI_Plugins_linux_${arch}.tar.gz ] ; then
        Echo extracting TDI_Plugins_linux_x86_64.tar.gz
        gzip -d -c $src/TDI_Plugins_linux_${arch}.tar.gz | tar -x -f - -C $dst
    fi
    Echo extracting TDI_ServerLinuxX86_64.tar.gz
    gzip -d -c $src/TDI_ServerLinuxX86_64.tar.gz | tar -x -f - -C $dst
    ;;
*Linux*s390x*)
    set -e
	echo "s390x*"
	Echo extracting TDI_BaseI5OS.tar.gz
	gzip -d -c $src/TDI_BaseI5OS.tar.gz | tar -x -f - -C $dst
	Echo extracting TDI_ServerI5OS.tar.gz
	gzip -d -c $src/TDI_ServerI5OS.tar.gz | tar -x -f - -C $dst
	;;
*AIX*)
    set -e
	# The plugins archive is optional - not every build ships it.
	if [ -f $src/TDI_Plugins_aix_ppc.tar.gz ] ; then
		Echo extracting TDI_Plugins_aix_ppc.tar.gz
		gzip -d -c $src/TDI_Plugins_aix_ppc.tar.gz | tar -x -f - -C $dst
	fi
	Echo extracting TDI_ServerAixPPC.tar.gz
	gzip -d -c $src/TDI_ServerAixPPC.tar.gz | tar -x -f - -C $dst
	;;
*Darwin*x86_64*)
    set -e
	Echo extracting eclipsece-macosx.cocoa.x86_64.tar.gz
	gzip -d -c $src/eclipsece-macosx.cocoa.x86_64.tar.gz | tar -x -f - -C $dst
	Echo extracting TDI_CEUNIX.tar.gz
	gzip -d -c $src/TDI_CEUNIX.tar.gz | tar -x -f - -C $dst
	;;
*Darwin*arm64*)
    set -e
	Echo extracting eclipsece-macosx.cocoa.aarch64.tar.gz
    gzip -d -c $src/eclipsece-macosx.cocoa.aarch64.tar.gz | tar -x -f - -C $dst
	Echo extracting TDI_CEUNIX.tar.gz
	gzip -d -c $src/TDI_CEUNIX.tar.gz | tar -x -f - -C $dst
	;;
esac

# Fix the path for the CE.
#if [ -d $dst/eclipsece ] ; then
 #   mkdir -p $dst/ce
 #   mv $dst/eclipsece $dst/ce/
#fi

# On MacOS we also need to massage the location of the miadmin binary.
eclipse_root=$dst/ce/eclipsece
if [ `uname` = "Darwin" -a -d $eclipse_root ] ; then
    #mv $eclipse_root/MacOS/miadmin $eclipse_root/miadmin.app/Contents/MacOS
    #rm -rf $eclipse_root/MacOS
    chmod 755 $eclipse_root/miadmin.app/Contents/MacOS/miadmin

    # We also want to correct the default workspace location.
    echo "osgi.instance.area.default=$dst/workspace" \
            >> $eclipse_root/configuration/config.ini
fi

# Fix the permissions.
chmod 755 $dst/bin/*
chmod 755 $dst/ibm*
chmod 755 $dst/serverapi/*.sh
#chmod 755 $dst/ibmditk
chmod 755 $dst/ibmdisrv

# Scripts outside bin/. The nested tars are built by Ant with mode 644, so
# their exec bits are set here. Not every install has these folders.
for f in $dst/performance/*.sh $dst/tools/CSMigration/*.sh; do
    if [ -f "$f" ] ; then
        chmod 755 "$f"
    fi
done

if [ -f $dst/ce/eclipsece/miadmin ] ; then
    chmod 755 $dst/ce/eclipsece/miadmin
fi

# Set up Java.  The package ships the new JRE, so it replaces the one which is
# installed now.  The archive is unpacked to a temporary folder first, so the old
# JRE is only removed once the new one is ready.
Echo extracting_java

jvm_dir=$dst/jvm
jre_archive=`ls $src/ibm-semeru-open-jre_*.tar.gz 2>/dev/null | head -1`

if [ -n "$jre_archive" ] ; then
    jre_tmp=$dst/jvm_update_tmp
    rm -rf "$jre_tmp"
    mkdir -p "$jre_tmp"
    gzip -d -c "$jre_archive" | tar -x -f - -C "$jre_tmp"
    new_jre=`ls -d "$jre_tmp"/jdk-21.*-jre 2>/dev/null | head -1`
    if [ -z "$new_jre" ] ; then
        echo "Error - $jre_archive does not contain a jdk-21.*-jre folder."
        rm -rf "$jre_tmp"
        exit 1
    fi

    if [ `uname` = "Darwin" ] ; then
        # The JRE folders are kept in $dst and jvm is a link to the active one.
        jre_name=`basename "$new_jre"`
        rm -rf "$dst/$jre_name"
        mv "$new_jre" "$dst/$jre_name"
        ln -sfn "$dst/$jre_name/Contents/Home" "$jvm_dir"
        for old_jre in "$dst"/jdk-21.*-jre ; do
            if [ -d "$old_jre" -a "$old_jre" != "$dst/$jre_name" ] ; then
                rm -rf "$old_jre"
            fi
        done
    else
        mkdir -p "$jvm_dir"
        rm -rf "$jvm_dir/jre.old"
        if [ -d "$jvm_dir/jre" ] ; then
            mv "$jvm_dir/jre" "$jvm_dir/jre.old"
        fi
        mv "$new_jre" "$jvm_dir/jre"
        rm -rf "$jvm_dir/jre.old"
    fi
    rm -rf "$jre_tmp"
fi

# Fix up the global.properties file.  We use sed for this.  It would be
# nice to be able to use the 'sed -i' for inplace editing, but this doesn't
# work on MAC systems.

prop=$dst/etc/global.properties

sed "s|\\\$TDI_SYSTEM_STORE_PORT\\$|1527|g" $prop > $prop.tmp
mv $prop.tmp $prop

sed "s|\\\$TDI_REST_API_PORT\\$|1098|g" $prop > $prop.tmp
mv $prop.tmp $prop

sed "s|\\\$TDI_SERVER_PORT\\$|1099|g" $prop > $prop.tmp
mv $prop.tmp $prop

# Set up TDI
$dst/bin/tdiSetJavaHome.sh $dst/jvm
$dst/bin/setDefaultSolDir.sh $dst
$dst/bin/tdiSetBackupDir.sh default

# We also want to protect the properties within the global.properties file.
export PATH="$dst/serverapi:$PATH"

cryptoutils.sh -input $prop -output $prop -mode encrypt_props \
    -keystore $dst/testserver.jks -storepass server -alias server

# On a MacOS box the application is marked as quarantined.  We need to
# remove the quarantine, otherwise the application won't start.

if [ `uname` = "Darwin" -a -d $dst/ce ] ; then
    xattr -r -d com.apple.quarantine $dst/ce/eclipsece/miadmin.app
fi

# Create the registry file.
cat > $dst/.registry << EOF
<FIXES>
</FIXES>
<EDITION>
   Identity
</EDITION>
<LICENSE>
   Full
</LICENSE>
<LEVEL>
   `grep version $src/build.properties | cut -f 2 -d '='`
</LEVEL>
<BASE>
</BASE>
<SERVER>
</SERVER>
<CE>
</CE>
<EXAMPLES>
</EXAMPLES>
<PLUGINS>
</PLUGINS>
EOF

#version=`grep version $src/build.properties | cut -f 2 -d '='`
cp  $dst/maintenance/BACKUP/$PREV_VERSION/etc/global.properties $dst/etc/global.properties
cp  $dst/maintenance/BACKUP/$PREV_VERSION/etc/log4j2.xml $dst/etc/log4j2.xml
cp  $dst/maintenance/BACKUP/$PREV_VERSION/etc/di_castor_mapping.xml $dst/etc/di_castor_mapping.xml
cp  $dst/maintenance/BACKUP/$PREV_VERSION/etc/derby.properties $dst/etc/derby.properties
rm -rf $dst/jars/3rdparty/others/castor-core-1.4.1.jar
rm -rf $dst/jars/3rdparty/others/castor-xml-1.4.1.jar
rm -rf $dst/etc/TDI1000.SYS2

# Remove the OLD log4j jars, but only if the new 2.26.1 jars are present, so
# the install is never left without a log4j.
if [ -f $dst/jars/3rdparty/others/log4j-core-2.26.1.jar ]; then
    rm -f $dst/jars/3rdparty/others/log4j-1.2-2.20.0.jar
    rm -f $dst/jars/3rdparty/others/log4j-api-2.20.0.jar
    rm -f $dst/jars/3rdparty/others/log4j-core-2.20.0.jar
    rm -f $dst/jars/3rdparty/others/log4j-1.2-api-2.25.4.jar
    rm -f $dst/jars/3rdparty/others/log4j-api-2.25.4.jar
    rm -f $dst/jars/3rdparty/others/log4j-core-2.25.4.jar
fi

# Remove the OLD Axis2 1.7.x / 1.8.x jars, but only if the new Axis2 2.x kernel is installed, so the install is
# never left without Axis2 (and a package which still ships Axis2 1.x never has
# its own jars removed). The archive extraction overwrites same-named files but
# never deletes files that were dropped or renamed.
# The Axis2 jars in the install folder have no version in their name (for
# example axis2-saaj.jar), so the version is read from the jar manifest.
AXIS2_DIR=$dst/jars/3rdparty/IBM/axis2

# Print the Implementation-Version of the jar given as $1 (empty if unknown).
jar_version() {
    unzip -p "$1" META-INF/MANIFEST.MF 2>/dev/null | tr -d '\r' \
        | sed -n 's/^Implementation-Version: *//p' | sed -n '1p' || true
}

if [ -f $AXIS2_DIR/axis2-kernel.jar ] ; then
    axis2_version=`jar_version $AXIS2_DIR/axis2-kernel.jar`
    case "$axis2_version" in
    [2-9].*)

        # Axis2 jars which are still 1.7.x / 1.8.x. This also catches the ones
        # dropped in Axis2 2.x (axis2-fastinfoset, axis2-jibx,
        # axis2-soapmonitor-servlet, axis2-transport-xmpp).
        for jar in $AXIS2_DIR/axis2-*.jar ; do
            [ -f "$jar" ] || continue
            case "`jar_version $jar`" in
            1.7.*|1.8.*) rm -f "$jar" ;;
            esac
        done

        # Jars with the old version in the file name (Axis2 1.7.x / 1.8.x,
        # mex 1.x, Axiom 1.x).
        rm -f $AXIS2_DIR/axis2-*-1.7.*.jar
        rm -f $AXIS2_DIR/axis2-*-1.8.*.jar
        rm -f $AXIS2_DIR/mex-1.7.*.jar $AXIS2_DIR/mex-1.7.*.mar
        rm -f $AXIS2_DIR/mex-1.8.*.jar $AXIS2_DIR/mex-1.8.*.mar
        rm -f $AXIS2_DIR/axiom-*-1.[0-9]*.jar
        rm -f $AXIS2_DIR/guava-31.*.jar $AXIS2_DIR/guava-32.*.jar
        rm -f $AXIS2_DIR/xsom-2.*.jar
        rm -f $AXIS2_DIR/okio-2.*.jar

        ;;
    *)
        ;;
    esac
fi

# The new OSGi bundles are in place, so the old ones can go.
rm -rf "$dst/osgi/plugins.old"

# Version change at the last step if everything is fine
gzip -d -c ${src}/${BASE_ARCHIVE} | tar -x -f - -C $dst etc/build.properties

# Finished.
Echo complete

exit 0

