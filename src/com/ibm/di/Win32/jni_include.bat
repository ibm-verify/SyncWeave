@echo off
rem Copyright contributors to the SyncWeave project
rem
rem SPDX-License-Identifier: Apache-2.0
rem
rem =========================================================================
rem  Sets JNI_INCLUDE for the JNI connector DLL builds, in the caller's
rem  environment (no setlocal on purpose).
rem
rem  Uses JNI_INCLUDE if it is already set, else %JAVA_HOME%\include.
rem  Checks that jni.h is there and that jni_md.h is in it or in win32\.
rem  The old IBM build used %ADKS_ROOT%\ibm\jdk\1.5\include, which is not in
rem  this repository; any current JDK's headers work for these DLLs.
rem =========================================================================

if not defined JNI_INCLUDE (
    if not defined JAVA_HOME (
        echo [ERROR] JAVA_HOME is not set, so the JNI headers cannot be found.
        echo         Run ". .\setup_env.ps1" first, or set JNI_INCLUDE.
        exit /b 1
    )
    set "JNI_INCLUDE=%JAVA_HOME%\include"
)

if not exist "%JNI_INCLUDE%\jni.h" (
    echo [ERROR] jni.h not found in "%JNI_INCLUDE%". JAVA_HOME must point to a full JDK.
    exit /b 1
)
if exist "%JNI_INCLUDE%\win32\jni_md.h" exit /b 0
if exist "%JNI_INCLUDE%\jni_md.h" exit /b 0
echo [ERROR] jni_md.h not found in "%JNI_INCLUDE%" or "%JNI_INCLUDE%\win32".
exit /b 1
