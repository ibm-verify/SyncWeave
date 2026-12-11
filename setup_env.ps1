# Copyright contributors to the SyncWeave project
#
# SPDX-License-Identifier: Apache-2.0

#
# SyncWeave Native Windows Build Environment Initializer (PowerShell)
# Usage: . .\setup_env.ps1
# Works in Windows PowerShell 5.1 and PowerShell 7+.
#

$workspaceRoot = (Get-Item $PSScriptRoot).FullName
$env:SYNC_HOME = $workspaceRoot
$env:TOOLS_HOME = "$workspaceRoot\tools"

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "  SyncWeave Native Build Environment Setup (Windows/PS)" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan

# 1. Detect / Configure JAVA_HOME
if (-not $env:JAVA_HOME -or -not (Test-Path "$env:JAVA_HOME\bin\javac.exe" -ErrorAction SilentlyContinue)) {
    $jdkSearchPaths = @(
        # Windows JDK from setup-jdk.ps1, kept apart from setup-jdk.sh's Linux JDK.
        "$workspaceRoot\adks\ibm\jdk\windows-x64\jdk-21*",
        "$workspaceRoot\adks\ibm\jdk\jdk-21*",
        "$workspaceRoot\adks\ibm\jdk\jdk-11*",
        "C:\Program Files\Eclipse Adoptium\jdk-21*",
        "C:\Program Files\Eclipse Adoptium\jdk-17*",
        "C:\Program Files\Eclipse Adoptium\jdk-11*",
        "C:\Program Files\Semeru\jdk-21*",
        "C:\Program Files\Semeru\jdk-17*",
        "C:\Program Files\Semeru\jdk-11*",
        "C:\Program Files\Java\jdk-21*",
        "C:\Program Files\Java\jdk-17*",
        "C:\Program Files\Java\jdk-11*"
    )
    
    foreach ($pattern in $jdkSearchPaths) {
        $match = Get-Item $pattern -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($match -and (Test-Path "$($match.FullName)\bin\javac.exe")) {
            $env:JAVA_HOME = $match.FullName
            break
        }
    }
}

if ($env:JAVA_HOME -and (Test-Path "$env:JAVA_HOME\bin\java.exe")) {
    $env:Path = "$env:JAVA_HOME\bin;" + $env:Path
    # java -version writes to stderr; in Windows PowerShell 5.1 that becomes an ErrorRecord, so take its text
    $javaVer = "$(& "$env:JAVA_HOME\bin\java.exe" -version 2>&1 | Select-Object -First 1)"
    Write-Host "[OK] JAVA_HOME : $env:JAVA_HOME ($javaVer)" -ForegroundColor Green
} else {
    Write-Host "[WARN] JAVA_HOME is not set to a valid JDK with javac.exe." -ForegroundColor Yellow
    Write-Host "       Run .\setup-jdk.ps1 to unpack the IBM Semeru JDK into adks\ibm\jdk, then load this script again." -ForegroundColor Yellow
}

# The JREs that "ant images" bundles into the install packages (install\build.xml).
$jreFiles = @(Get-ChildItem -Path "$workspaceRoot\adks\ibm\jre" -Filter 'ibm-semeru-open-jre_*' -File -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -notlike '*.part' })
if ($jreFiles.Count -ge 6) {
    Write-Host "[OK] JREs      : $($jreFiles.Count) installer JREs in adks\ibm\jre" -ForegroundColor Green
} else {
    Write-Host "[INFO] JREs    : $($jreFiles.Count) of 6 installer JREs in adks\ibm\jre; 'ant images' needs them (run .\setup-jdk.ps1)" -ForegroundColor Gray
}

# 2. Detect / Configure ANT_HOME
if (-not $env:ANT_HOME -or -not (Test-Path "$env:ANT_HOME\bin\ant.bat" -ErrorAction SilentlyContinue)) {
    $antSearchPaths = @(
        "$workspaceRoot\ant\apache-ant-*",
        "C:\Program Files\apache-ant-*",
        "C:\apache-ant-*",
        "C:\tools\apache-ant-*"
    )
    foreach ($pattern in $antSearchPaths) {
        $match = Get-Item $pattern -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($match -and (Test-Path "$($match.FullName)\bin\ant.bat")) {
            $env:ANT_HOME = $match.FullName
            break
        }
    }
}

if ($env:ANT_HOME -and (Test-Path "$env:ANT_HOME\bin\ant.bat")) {
    $env:Path = "$env:ANT_HOME\bin;" + $env:Path
    Write-Host "[OK] ANT_HOME  : $env:ANT_HOME" -ForegroundColor Green
} else {
    $antInPath = Get-Command ant -ErrorAction SilentlyContinue
    if ($antInPath) {
        Write-Host "[OK] Ant found in PATH: $($antInPath.Source)" -ForegroundColor Green
    } else {
        Write-Host "[WARN] Apache Ant was not found in ANT_HOME or PATH." -ForegroundColor Yellow
    }
}

# Ivy has to be on Ant's own classpath. "-lib" in ANT_ARGS does that for every
# ant run without copying ivy.jar into the Ant installation.
$ivyJar = "$workspaceRoot\ivy\ivy.jar"
$ivyInAnt = $env:ANT_HOME -and (Get-ChildItem -Path "$env:ANT_HOME\lib" -Filter 'ivy*.jar' -ErrorAction SilentlyContinue)
if ($ivyInAnt) {
    Write-Host "[OK] Ivy       : in $env:ANT_HOME\lib" -ForegroundColor Green
} elseif (Test-Path $ivyJar) {
    if ("$env:ANT_ARGS" -notlike "*ivy.jar*") { $env:ANT_ARGS = ("$env:ANT_ARGS -lib `"$ivyJar`"").Trim() }
    Write-Host "[OK] Ivy       : $ivyJar (through ANT_ARGS)" -ForegroundColor Green
} else {
    Write-Host "[WARN] Ivy: $ivyJar not found; 'ant resolve' will fail." -ForegroundColor Yellow
}

# 3. Detect Python 3, with lxml for the TMS XML to .properties conversion.
# Run each python.exe on PATH and take the first that works. The python.exe in
# WindowsApps is either the Microsoft Store Python (works) or, when no Python
# is installed, a stub that prints "Python was not found" and exits 9009.
$pythonCmd = $null
$pyVer = $null
foreach ($candidate in @(Get-Command python.exe -All -ErrorAction SilentlyContinue)) {
    $out = & $candidate.Source -c 'import sys; print(sys.version.split()[0]); sys.exit(0 if sys.version_info[0] == 3 else 1)' 2>$null
    if ($LASTEXITCODE -eq 0 -and $out) { $pythonCmd = $candidate; $pyVer = "$out".Trim(); break }
}
if ($pythonCmd) {
    # Ant runs "python"; make sure that finds this one and not an earlier stub.
    $firstPython = Get-Command python.exe -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($firstPython.Source -ne $pythonCmd.Source) { $env:Path = "$(Split-Path -Parent $pythonCmd.Source);" + $env:Path }
    Write-Host "[OK] Python    : $($pythonCmd.Source) (Python $pyVer)" -ForegroundColor Green
    & $pythonCmd.Source -c 'import lxml.etree' 2>$null
    if ($LASTEXITCODE -eq 0) {
        Write-Host "[OK] lxml      : installed" -ForegroundColor Green
    } else {
        Write-Host "[WARN] lxml is not installed; the build needs it. Run: python -m pip install lxml" -ForegroundColor Yellow
    }
} else {
    Write-Host "[WARN] Python 3 was not found in PATH (install it, or run 'python' once to get it from the Microsoft Store)." -ForegroundColor Yellow
}

# 4. Detect MSVC / Visual Studio C++ Environment (for Win32 components)
$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
if (Test-Path $vswhere) {
    $vsPath = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    if ($vsPath) {
        $env:VS_INSTALL_DIR = $vsPath
        $vcvarsall = "$vsPath\VC\Auxiliary\Build\vcvarsall.bat"
        if (Test-Path $vcvarsall) {
            $env:VCVARSALL_BAT = $vcvarsall
            Write-Host "[OK] MSVC C++  : $vcvarsall (64-bit)" -ForegroundColor Green
        }
    }
}
if (-not $env:VCVARSALL_BAT) {
    Write-Host "[INFO] MSVC C++ : not found; add -Dskip.win32.native=true to ant (the prebuilt native files are packaged)" -ForegroundColor Gray
}

# 5. Notes C API SDK (optional, only for domchdet.dll; see docs\WINDOWS_BUILD_GUIDE.md)
if ($env:NOTES_SDK_HOME -or $env:NOTES_SDK_INCLUDE) {
    $notesInc = if ($env:NOTES_SDK_INCLUDE) { $env:NOTES_SDK_INCLUDE } else { "$env:NOTES_SDK_HOME\include" }
    if (Test-Path "$notesInc\global.h") {
        Write-Host "[OK] Notes SDK : $notesInc" -ForegroundColor Green
    } else {
        Write-Host "[WARN] Notes SDK set, but global.h is not in $notesInc" -ForegroundColor Yellow
    }
} else {
    Write-Host "[INFO] Notes SDK : not set (only needed to rebuild domchdet.dll)" -ForegroundColor Gray
}

Write-Host "==========================================================" -ForegroundColor Cyan
$nativeArg = if ($env:VCVARSALL_BAT) { '' } else { ' "-Dskip.win32.native=true"' }
Write-Host "Environment configured. Build with, for example:" -ForegroundColor Cyan
Write-Host "  ant resolve rename_jars package$nativeArg" -ForegroundColor Cyan
Write-Host "  ant resolve rename_jars images$nativeArg      (install packages in ship\install)" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan
