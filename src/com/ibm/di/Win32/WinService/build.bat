@echo off
rem =========================================================================
rem  Builds the 64-bit Windows Service executable (ibmdiservice.exe)
rem =========================================================================

setlocal EnableDelayedExpansion

set USED_MAKEFILE=Makefile64

rem Check if nmake is already available in PATH
where nmake >nul 2>&1
if %ERRORLEVEL% equ 0 goto :do_build

rem Attempt to locate vcvarsall.bat via vswhere
set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
if exist "%VSWHERE%" (
    for /f "usebackq tokens=*" %%I in (`"%VSWHERE%" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath`) do (
        set "VS_DIR=%%I"
    )
)

if defined VS_DIR (
    if exist "%VS_DIR%\VC\Auxiliary\Build\vcvarsall.bat" (
        call "%VS_DIR%\VC\Auxiliary\Build\vcvarsall.bat" x64
        goto :do_build
    )
)

rem Fallback to legacy Visual Studio paths if modern VS is not found
if exist "C:\Program Files (x86)\Microsoft Visual Studio\2019\BuildTools\VC\Auxiliary\Build\vcvarsall.bat" (
    call "C:\Program Files (x86)\Microsoft Visual Studio\2019\BuildTools\VC\Auxiliary\Build\vcvarsall.bat" x64
    goto :do_build
)
if exist "C:\Program Files\Microsoft Visual Studio 9.0\VC\vcvarsall.bat" (
    call "C:\Program Files\Microsoft Visual Studio 9.0\VC\vcvarsall.bat" x86_amd64
    goto :do_build
)

echo [ERROR] MSVC C++ toolchain (nmake / cl.exe) could not be located.
exit /b 1

:do_build
echo Building ibmdiservice.exe using %USED_MAKEFILE%...
nmake /f %USED_MAKEFILE%
