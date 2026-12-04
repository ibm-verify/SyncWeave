@echo off
rem =========================================================================
rem  Builds the 64-bit Domino Change Detection connector DLL (domchdet.dll).
rem  Output: bin64\domchdet.dll
rem
rem  Needs a 64-bit MSVC toolchain, a JDK (see jni_include.bat) and the
rem  HCL/IBM Notes C API SDK (8.5 or later), which is not in this repository.
rem  Point to the SDK with either:
rem    NOTES_SDK_HOME     SDK root, holding include\global.h and the 64-bit
rem                       notes.lib in lib\mswin64, lib\64 or lib
rem  or both of:
rem    NOTES_SDK_INCLUDE  folder holding global.h
rem    NOTES_SDK_LIB      folder holding the 64-bit notes.lib
rem  If none is set but ADKS_ROOT is, %ADKS_ROOT%\ibm\notes\8.5 is used, as
rem  the old IBM build did.
rem =========================================================================

setlocal
cd /d "%~dp0"

if not defined NOTES_SDK_HOME if defined ADKS_ROOT set "NOTES_SDK_HOME=%ADKS_ROOT%\ibm\notes\8.5"

if not defined NOTES_SDK_INCLUDE if defined NOTES_SDK_HOME set "NOTES_SDK_INCLUDE=%NOTES_SDK_HOME%\include"

if not defined NOTES_SDK_LIB if defined NOTES_SDK_HOME (
    if exist "%NOTES_SDK_HOME%\lib\mswin64\notes.lib" (
        set "NOTES_SDK_LIB=%NOTES_SDK_HOME%\lib\mswin64"
    ) else if exist "%NOTES_SDK_HOME%\lib\64\notes.lib" (
        set "NOTES_SDK_LIB=%NOTES_SDK_HOME%\lib\64"
    ) else (
        set "NOTES_SDK_LIB=%NOTES_SDK_HOME%\lib"
    )
)

if not defined NOTES_SDK_INCLUDE goto :no_sdk
if not defined NOTES_SDK_LIB goto :no_sdk
if not exist "%NOTES_SDK_INCLUDE%\global.h" (
    echo [ERROR] Notes C API SDK header not found: "%NOTES_SDK_INCLUDE%\global.h"
    echo         Fix NOTES_SDK_HOME or NOTES_SDK_INCLUDE.
    exit /b 1
)
if not exist "%NOTES_SDK_LIB%\notes.lib" (
    echo [ERROR] Notes C API SDK library not found: "%NOTES_SDK_LIB%\notes.lib"
    echo         Fix NOTES_SDK_HOME or NOTES_SDK_LIB. It must be the 64-bit notes.lib.
    exit /b 1
)

call "%~dp0..\jni_include.bat" || exit /b 1
call "%~dp0..\msvc_x64_env.bat" || exit /b 1

echo Notes C API SDK: include "%NOTES_SDK_INCLUDE%", lib "%NOTES_SDK_LIB%"
echo Building domchdet.dll using Makefile64...
nmake /nologo /f Makefile64 "JNI_INCLUDE=%JNI_INCLUDE%" "NOTES_SDK_INCLUDE=%NOTES_SDK_INCLUDE%" "NOTES_SDK_LIB=%NOTES_SDK_LIB%"
if errorlevel 1 (
    echo [ERROR] domchdet.dll build failed.
    exit /b 1
)
exit /b 0

:no_sdk
echo [ERROR] The Notes C API SDK is needed to build domchdet.dll and is not in this
echo         repository. Set NOTES_SDK_HOME to the SDK root, or set NOTES_SDK_INCLUDE
echo         and NOTES_SDK_LIB. See docs\WINDOWS_BUILD_GUIDE.md.
exit /b 2
