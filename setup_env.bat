@echo off
rem =========================================================================
rem  SyncWeave Native Windows Build Environment Initializer (Command Prompt)
rem  Usage: call setup_env.bat
rem =========================================================================

set "SYNC_HOME=%~dp0"
if "%SYNC_HOME:~-1%"=="\" set "SYNC_HOME=%SYNC_HOME:~0,-1%"
set "TOOLS_HOME=%SYNC_HOME%\tools"

echo ==========================================================
echo   SyncWeave Native Build Environment Setup (Windows/CMD)
echo ==========================================================

rem 1. Check / Discover JAVA_HOME
if defined JAVA_HOME goto :check_java
for /d %%I in ("%SYNC_HOME%\adks\ibm\jdk\jdk-21*" "%SYNC_HOME%\adks\ibm\jdk\jdk-11*" "C:\Program Files\Eclipse Adoptium\jdk-21*" "C:\Program Files\Eclipse Adoptium\jdk-17*" "C:\Program Files\Semeru\jdk-21*" "C:\Program Files\Semeru\jdk-11*" "C:\Program Files\Java\jdk-21*" "C:\Program Files\Java\jdk-17*") do (
    if exist "%%~I\bin\javac.exe" (
        set "JAVA_HOME=%%~I"
        goto :check_java
    )
)

:check_java
if defined JAVA_HOME (
    set "PATH=%JAVA_HOME%\bin;%PATH%"
    echo [OK] JAVA_HOME : %JAVA_HOME%
) else (
    echo [WARN] JAVA_HOME is not set to a valid JDK.
)

rem 2. Check / Discover ANT_HOME
if defined ANT_HOME goto :check_ant
for /d %%I in ("%SYNC_HOME%\ant\apache-ant-*" "C:\Program Files\apache-ant-*" "C:\apache-ant-*" "C:\tools\apache-ant-*") do (
    if exist "%%~I\bin\ant.bat" (
        set "ANT_HOME=%%~I"
        goto :check_ant
    )
)

:check_ant
if defined ANT_HOME (
    set "PATH=%ANT_HOME%\bin;%PATH%"
    echo [OK] ANT_HOME  : %ANT_HOME%
) else (
    where ant >nul 2>&1
    if %ERRORLEVEL% equ 0 (
        echo [OK] Ant found in PATH.
    ) else (
        echo [WARN] Apache Ant not found in ANT_HOME or PATH.
    )
)

rem 3. Check Python 3
where python >nul 2>&1
if %ERRORLEVEL% equ 0 (
    echo [OK] Python 3 found in PATH.
) else (
    echo [WARN] Python 3 not found in PATH.
)

rem 4. Discover MSVC 64-bit environment
set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
if exist "%VSWHERE%" (
    for /f "usebackq tokens=*" %%I in (`"%VSWHERE%" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath`) do (
        set "VS_INSTALL_DIR=%%I"
    )
)

if defined VS_INSTALL_DIR (
    if exist "%VS_INSTALL_DIR%\VC\Auxiliary\Build\vcvarsall.bat" (
        set "VCVARSALL_BAT=%VS_INSTALL_DIR%\VC\Auxiliary\Build\vcvarsall.bat"
        echo [OK] MSVC C++  : %VS_INSTALL_DIR%
    )
)

echo ==========================================================
echo Environment configured. Run 'ant -f build.xml' to build.
echo ==========================================================
