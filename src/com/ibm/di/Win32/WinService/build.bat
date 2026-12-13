@echo off
rem =========================================================================
rem  Builds the 64-bit Windows Service executable (ibmdiservice.exe).
rem  Output: bin64\ibmdiservice.exe
rem  Exits non-zero on any failure, so Ant's compile-win32-service fails too.
rem =========================================================================

setlocal
cd /d "%~dp0"

call "%~dp0..\msvc_x64_env.bat" || exit /b 1

echo Building ibmdiservice.exe using Makefile64...
nmake /nologo /f Makefile64
if errorlevel 1 (
    echo [ERROR] ibmdiservice.exe build failed.
    exit /b 1
)
exit /b 0
