#!/bin/sh

#
# Copyright contributors to the SyncWeave project
set -e

src=`dirname $0`

#############################################################################
# Display a message 

Echo() {
    name=$1; shift

    # Work out the name of the catalog file which is to be used.
    cat_lang=en

    case "$LANG" in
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

if [ $# -ne 1 ] ; then
    Echo usage "$0"
    exit 1
fi

dst=$1

if [ -d $dst ] ; then
    Echo already_exists "$dst"
    exit 1
fi

# Check to ensure that this installation is being run on the correct 
# platform.  We do this by checking the platform, and ensuring that the
# corresponding eclipse zip file is present.

file_to_check=

case `uname -a` in
    *Darwin*x86_64*) 
        file_to_check=$src/eclipsece-macosx.cocoa.x86_64.tar.gz
        ;;
    *Darwin*arm64*) 
        file_to_check=$src/eclipsece-macosx.cocoa.aarch64.tar.gz
        ;;
    *Linux*x86_64*) 
        file_to_check=$src/eclipsece-linux.gtk.x86_64.tar.gz
        ;;
    *Linux*s390x*)
        set +e
        file_to_check=`ls $src/ibm-semeru-open-jre_s390x_linux_*.tar.gz 2>/dev/null`
        set -e
        ;;
    *AIX*)
        set +e
        file_to_check=`ls $src/ibm-semeru-open-jre_ppc64_aix_*.tar.gz 2>/dev/null`
        set -e
        ;;
esac

if [ -z "$file_to_check" -o ! -f "$file_to_check" ] ; then
    Echo bad_platform
    exit 1
fi

mkdir -p $dst

if [ `uname` = "AIX" ] ; then
    PATH="$PATH:/usr/lib/instl"
fi

dst=`realpath $dst`

# Extract the TDI zips to the destination directory...
for i in `ls $src/*.zip 2>/dev/null`; do
    extract=0

    if [ `basename $0` = "install_ce.sh" ] ; then
        case `basename $i` in
            TDI_*) extract=1 ;;
            eclipsece-*) extract=1 ;;
            ibm-semeru-*) extract=1 ;;
        esac
    else
        case `basename $i` in
            TDI_Base*) extract=1 ;;
            TDI_Server*) extract=1 ;;
            TDI_Plugins*) extract=1 ;;
            TDI_LUM*) extract=1 ;;
            ibm-semeru-*) extract=1 ;;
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
            eclipsece-*) extract=1 ;;
            ibm-semeru-*) extract=1 ;;
        esac
    else
        case `basename $i` in
            TDI_Base*) extract=1 ;;
            TDI_Server*) extract=1 ;;
            TDI_Plugins*) extract=1 ;;
            TDI_LUM*) extract=1 ;;
            ibm-semeru-*) extract=1 ;;
        esac
    fi

    if [ $extract -eq 1 ] ; then
        Echo extracting "`basename $i`"
        gzip -d -c $i | tar -x -f - -C $dst
    fi
done

# Fix the path for the CE.
if [ -d $dst/eclipsece ] ; then
    mkdir -p $dst/ce
    mv $dst/eclipsece $dst/ce/
fi

# On MacOS we also need to massage the location of the miadmin binary.
# The eclipse.brand assemble step flattens Eclipse.app/Contents into the
# archive root, so the launcher arrives at MacOS/miadmin (a sibling of
# miadmin.app/) rather than inside miadmin.app/Contents/MacOS/.  Create
# the Contents/MacOS directory before moving the binary into it.
eclipse_root=$dst/ce/eclipsece
if [ `uname` = "Darwin" -a -d $eclipse_root ] ; then
    mkdir -p $eclipse_root/miadmin.app/Contents/MacOS
    mv $eclipse_root/MacOS/miadmin $eclipse_root/miadmin.app/Contents/MacOS/miadmin
    rm -rf $eclipse_root/MacOS
    chmod 755 $eclipse_root/miadmin.app/Contents/MacOS/miadmin

    # Copy Info.plist into the .app bundle so NSBundle can resolve the install
    # area correctly when miadmin.app is launched via Finder or LaunchServices.
    cp $eclipse_root/Info.plist $eclipse_root/miadmin.app/Contents/Info.plist

    # Write miadmin.ini so the Eclipse C launcher finds its companion shared
    # library regardless of how the .app is started (ibmditk, Finder, or open).
    # The path is relative: 3 levels up from Contents/MacOS/ lands at eclipsece/.
    launcher_so=`ls $eclipse_root/plugins/org.eclipse.equinox.launcher.cocoa.macosx.aarch64_*/eclipse_*.so 2>/dev/null | head -1`
    if [ -z "$launcher_so" ] ; then
        launcher_so=`ls $eclipse_root/plugins/org.eclipse.equinox.launcher.cocoa.macosx.x86_64_*/eclipse_*.so 2>/dev/null | head -1`
    fi
    if [ -n "$launcher_so" ] ; then
        # Convert to a path relative to Contents/MacOS/
        rel_so=`echo "$launcher_so" | sed "s|$eclipse_root/|../../../|"`
        printf -- '--launcher.library\n%s\n-vmargs\n-DTDI_HOME_DIR=../../../..\n' "$rel_so" \
            > $eclipse_root/miadmin.app/Contents/MacOS/miadmin.ini
    fi

    # The native launcher cannot locate the splash image inside the plugin jar
    # (and cannot find plugins/ from within miadmin.app), so extract it next to
    # the plugins and let ibmditk pass its absolute path via -showsplash.
    rcp_jar=`ls $eclipse_root/plugins/com.ibm.tdi.rcp_*.jar 2>/dev/null | head -1`
    if [ -n "$rcp_jar" ] ; then
        unzip -p "$rcp_jar" splash.bmp > $eclipse_root/splash.bmp 2>/dev/null

        # Dock/Finder icon referenced by CFBundleIconFile (Eclipse.icns) in Info.plist.
        mkdir -p $eclipse_root/miadmin.app/Contents/Resources
        unzip -p "$rcp_jar" icons/Eclipse.icns \
            > $eclipse_root/miadmin.app/Contents/Resources/Eclipse.icns 2>/dev/null
    fi

    # We also want to correct the default workspace location.
    echo "osgi.instance.area.default=$dst/workspace" \
            >> $eclipse_root/configuration/config.ini
fi

# Fix the permissions.
chmod 755 $dst/bin/*
chmod 755 $dst/ibm*
chmod 755 $dst/serverapi/*.sh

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

# Set up Java.
Echo extracting_java

jvm_dir=$dst/jvm

if [ `uname` = "Darwin" ] ; then
    ln -sf $dst/jdk-21.*-jre/Contents/Home $jvm_dir
else
    mkdir -p $jvm_dir

    mv $dst/jdk-21.*-jre $jvm_dir/jre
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
EOF

if [ `basename $0` = "install_ce.sh" ] ; then
cat >> $dst/.registry << EOF
<CE>
</CE>
<EXAMPLES>
</EXAMPLES>
<PLUGINS>
</PLUGINS>
EOF
fi

# Finished.
Echo complete

exit 0

