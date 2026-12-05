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

# 3. Detect Python 3
$pythonCmd = Get-Command python -ErrorAction SilentlyContinue
if ($pythonCmd) {
    $pyVer = & python --version 2>&1
    Write-Host "[OK] Python    : $($pythonCmd.Source) ($pyVer)" -ForegroundColor Green
} else {
    Write-Host "[WARN] Python 3 was not found in PATH." -ForegroundColor Yellow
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
Write-Host "Environment configured. Run 'ant -f build.xml' to build." -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan
