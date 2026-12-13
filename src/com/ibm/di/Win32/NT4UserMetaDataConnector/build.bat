@echo off
rem =========================================================================
rem  Builds the 64-bit Windows Users and Groups connector DLL
rem  (WindowsUsers.dll). Output: bin64\WindowsUsers.dll
rem
rem  Needs a 64-bit MSVC toolchain and a JDK. The JNI headers are taken from
rem  %JAVA_HOME%\include and %JAVA_HOME%\include\win32. Set JNI_INCLUDE to
rem  use another folder that holds jni.h (with jni_md.h in it or in win32\).
rem =========================================================================

setlocal
cd /d "%~dp0"

call "%~dp0..\jni_include.bat" || exit /b 1
call "%~dp0..\msvc_x64_env.bat" || exit /b 1

echo Building WindowsUsers.dll using Makefile64...
nmake /nologo /f Makefile64 "JNI_INCLUDE=%JNI_INCLUDE%"
if errorlevel 1 (
    echo [ERROR] WindowsUsers.dll build failed.
    exit /b 1
)
exit /b 0
