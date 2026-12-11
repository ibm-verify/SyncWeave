@echo off
rem Copyright contributors to the SyncWeave project
rem
rem SPDX-License-Identifier: Apache-2.0
rem
rem =========================================================================
rem  Puts a 64-bit (x64) MSVC toolchain on the environment of the caller.
rem
rem  Usage (from another batch file):
rem      call "%~dp0..\msvc_x64_env.bat" || exit /b 1
rem
rem  It does nothing when the shell is already a 64-bit MSVC environment
rem  (for example an "x64 Native Tools Command Prompt"). Having nmake on PATH
rem  is not enough: a 32-bit prompt also has nmake, and its x86 cl.exe and
rem  link.exe fail on the /MACHINE:X64 builds. In that case it calls
rem  vcvarsall.bat x64, which switches the environment to x64.
rem
rem  No setlocal here on purpose: the environment changes must reach the
rem  caller.
rem =========================================================================

rem VS 2017 and later developer prompts set VSCMD_ARG_TGT_ARCH.
if /i "%VSCMD_ARG_TGT_ARCH%"=="x64" goto :check_tools
rem Older (VS 2008 to 2015) x64 prompts set Platform=X64 instead.
if not defined VSCMD_ARG_TGT_ARCH if /i "%Platform%"=="x64" goto :check_tools

set "MSVC_VCVARSALL="
set "MSVC_VCVARS_ARG=x64"

rem setup_env.ps1 stores the vcvarsall.bat it found in VCVARSALL_BAT.
if defined VCVARSALL_BAT if exist "%VCVARSALL_BAT%" set "MSVC_VCVARSALL=%VCVARSALL_BAT%"

if not defined MSVC_VCVARSALL call :find_with_vswhere

if not defined MSVC_VCVARSALL (
    if exist "%ProgramFiles(x86)%\Microsoft Visual Studio\2019\BuildTools\VC\Auxiliary\Build\vcvarsall.bat" (
        set "MSVC_VCVARSALL=%ProgramFiles(x86)%\Microsoft Visual Studio\2019\BuildTools\VC\Auxiliary\Build\vcvarsall.bat"
    )
)
if not defined MSVC_VCVARSALL (
    if exist "%ProgramFiles%\Microsoft Visual Studio 9.0\VC\vcvarsall.bat" (
        set "MSVC_VCVARSALL=%ProgramFiles%\Microsoft Visual Studio 9.0\VC\vcvarsall.bat"
        set "MSVC_VCVARS_ARG=x86_amd64"
    )
)

if not defined MSVC_VCVARSALL (
    echo [ERROR] No 64-bit MSVC toolchain found. Install Visual Studio 2022 Build Tools
    echo         with the "Desktop development with C++" workload, or run this from an
    echo         "x64 Native Tools Command Prompt for VS".
    exit /b 1
)

echo Setting up 64-bit MSVC: "%MSVC_VCVARSALL%" %MSVC_VCVARS_ARG%
call "%MSVC_VCVARSALL%" %MSVC_VCVARS_ARG%
if errorlevel 1 (
    echo [ERROR] vcvarsall.bat %MSVC_VCVARS_ARG% failed.
    exit /b 1
)

:check_tools
where cl >nul 2>&1 || (echo [ERROR] cl.exe is not on PATH after MSVC setup.& exit /b 1)
where nmake >nul 2>&1 || (echo [ERROR] nmake.exe is not on PATH after MSVC setup.& exit /b 1)
exit /b 0

:find_with_vswhere
set "MSVC_VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
if not exist "%MSVC_VSWHERE%" exit /b 0
for /f "usebackq tokens=*" %%I in (`"%MSVC_VSWHERE%" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath`) do (
    if exist "%%I\VC\Auxiliary\Build\vcvarsall.bat" set "MSVC_VCVARSALL=%%I\VC\Auxiliary\Build\vcvarsall.bat"
)
exit /b 0
